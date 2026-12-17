import { Inject, Injectable, Logger } from '@nestjs/common';
import { createHash } from 'node:crypto';
import { ErreurMetier, statutDe } from '../http/erreurs.js';
import { estUuid } from '../http/validation.js';
import { MAGASIN_IDEMPOTENCE, type MagasinIdempotence } from './magasin.js';

/** Redis qui ne répond pas ne doit pas bloquer la demande : 503 après ce délai (lu à chaque appel). */
const delaiMagasinMs = () => Number(process.env.IDEMPOTENCE_DELAI_MS ?? 1500);

function avecDelai<T>(promesse: Promise<T>): Promise<T> {
  let minuterie: NodeJS.Timeout | undefined;
  const delai = new Promise<never>((_, rejeter) => {
    minuterie = setTimeout(() => rejeter(new Error('délai Redis dépassé')), delaiMagasinMs());
  });
  return Promise.race([promesse, delai]).finally(() => clearTimeout(minuterie));
}

/** JSON aux clés triées : deux corps équivalents ont la même empreinte. */
function jsonStable(v: unknown): string {
  if (Array.isArray(v)) return `[${v.map(jsonStable).join(',')}]`;
  if (v && typeof v === 'object') {
    return `{${Object.keys(v)
      .sort()
      .map((k) => `${JSON.stringify(k)}:${jsonStable((v as Record<string, unknown>)[k])}`)
      .join(',')}}`;
  }
  return JSON.stringify(v ?? null);
}

export interface ReponseHttp {
  statut: number;
  corps: unknown;
}

/**
 * Règle 5 : une création exige `Idempotency-Key`. Une même clé (par utilisateur) rejoue la réponse
 * conservée 24 h ; avec un autre corps, ou pendant que la première demande tourne, 409 `IDEMPOTENCE_CONFLIT`.
 * Les erreurs métier (4xx) sont conservées ; une erreur 5xx libère la clé pour permettre de réessayer.
 */
@Injectable()
export class Idempotence {
  private readonly logger = new Logger('Idempotence');
  constructor(@Inject(MAGASIN_IDEMPOTENCE) private readonly magasin: MagasinIdempotence) {}

  async executer(
    utilisateurId: string,
    cle: string | undefined,
    corps: unknown,
    traitement: () => Promise<ReponseHttp>,
  ): Promise<ReponseHttp> {
    if (!cle) throw new ErreurMetier('IDEMPOTENCY_KEY_REQUISE');
    if (!estUuid(cle))
      throw new ErreurMetier('VALIDATION', { champs: { 'Idempotency-Key': 'uuid attendu' } });

    const id = `idem:reservations:${utilisateurId}:${cle.toLowerCase()}`;
    const empreinte = createHash('sha256').update(jsonStable(corps)).digest('hex');
    const etat = await this.prendre(id, empreinte);
    if (etat.etat !== 'reserve') {
      if (etat.etat === 'termine' && etat.empreinte === empreinte) {
        return { statut: etat.statut, corps: etat.corps };
      }
      throw new ErreurMetier('IDEMPOTENCE_CONFLIT');
    }

    let reponse: ReponseHttp;
    try {
      reponse = await traitement();
    } catch (e) {
      if (e instanceof ErreurMetier && e.statut < 500) {
        // Rejouée telle quelle ; le filtre d'erreurs produira le même corps (dans la langue de la nouvelle demande).
        await this.magasin.conserver(id, {
          empreinte,
          statut: e.statut,
          corps: { erreur: e.code, details: e.details },
        });
      } else {
        await avecDelai(this.magasin.liberer(id)).catch(() => undefined);
      }
      throw e;
    }
    await this.conserver(id, { empreinte, ...reponse });
    return reponse;
  }

  /**
   * La réservation est déjà enregistrée : si Redis ne peut pas conserver la réponse, on la renvoie quand même.
   * La clé « en cours » expire seule ; un rejeu ultérieur obtiendrait 409 puis pourrait réessayer.
   */
  private async conserver(id: string, reponse: Parameters<MagasinIdempotence['conserver']>[1]) {
    await avecDelai(this.magasin.conserver(id, reponse)).catch((e: Error) =>
      this.logger.warn(`Réponse non conservée (${id}) : ${e.message}`),
    );
  }

  private async prendre(id: string, empreinte: string) {
    try {
      return await avecDelai(this.magasin.prendre(id, empreinte));
    } catch {
      throw new ErreurMetier('SERVICE_INDISPONIBLE', { dependance: 'redis' });
    }
  }
}

/** Rejoue une erreur conservée sous forme d'`ErreurMetier`, pour un corps identique à la première réponse. */
export function rejouer(reponse: ReponseHttp): ReponseHttp {
  const corps = reponse.corps as { erreur?: string; details?: Record<string, unknown> } | null;
  if (reponse.statut >= 400 && corps?.erreur) {
    const e = new ErreurMetier(corps.erreur as never, corps.details);
    if (statutDe(e.code) === reponse.statut) throw e;
  }
  return reponse;
}
