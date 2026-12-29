import { createHmac, timingSafeEqual } from 'node:crypto';
import type {
  DemandePaiement,
  DemandeRemboursement,
  DemandeVersement,
  EnTetes,
  FournisseurPaiement,
  NotificationPaiement,
  StatutFournisseur,
} from './fournisseur-paiement.js';
import { appelFetch, appelJson, chaine, lireCorps, montantEntier, type AppelHttp } from './http.js';

export interface OptionsCampay {
  /** « App username » et « App password » de l'application CamPay (Settings > API keys). */
  utilisateur: string;
  motDePasse: string;
  /** « Webhook key » : clé HS256 qui signe le champ `signature` des rappels. */
  cleWebhook: string;
  /** https://demo.campay.net (test, par défaut) ou https://www.campay.net (production). */
  urlBase?: string;
  http?: AppelHttp;
  maintenant?: () => number;
}

export const URL_CAMPAY_DEMO = 'https://demo.campay.net';

/**
 * CamPay (Cameroun, MTN et Orange). Flux : jeton (`POST /api/token/`), demande de débit
 * (`POST /api/collect/`, `external_reference` = notre paiementId), rappel sur le webhook
 * configuré dans le tableau de bord CamPay, ou lecture `GET /api/transaction/{reference}/`.
 *
 * Le rappel porte un champ `signature` : un JWT HS256 signé avec la « webhook key ».
 * Il arrive en GET (paramètres d'URL) ou en POST (JSON) ; les deux sont acceptés.
 */
export class Campay implements FournisseurPaiement {
  readonly nom = 'campay';
  private readonly urlBase: string;
  private readonly http: AppelHttp;
  private readonly maintenant: () => number;
  private jeton?: { valeur: string; expire: number };

  constructor(private readonly o: OptionsCampay) {
    if (!o.utilisateur || !o.motDePasse || !o.cleWebhook)
      throw new Error('CAMPAY_UTILISATEUR, CAMPAY_MOT_DE_PASSE et CAMPAY_CLE_WEBHOOK sont requis');
    this.urlBase = (o.urlBase || URL_CAMPAY_DEMO).replace(/\/+$/, '');
    this.http = o.http ?? appelFetch;
    this.maintenant = o.maintenant ?? Date.now;
  }

  async initier(d: DemandePaiement) {
    const corps = await this.appel('POST', '/api/collect/', {
      amount: String(d.montant),
      currency: 'XAF',
      from: d.telephone.replace(/^\+/, ''),
      description: `Commande Dschang Saveurs ${d.paiementId.slice(0, 8)}`,
      external_reference: d.paiementId,
    });
    const reference = chaine(corps.reference);
    if (!reference) throw new Error('CamPay : réponse sans référence');
    return { referenceAgregateur: reference };
  }

  verifierNotification(corpsBrut: Buffer, _enTetes: EnTetes): NotificationPaiement | null {
    const c = lireCorps(corpsBrut);
    if (!c) return null;
    const signature = chaine(c.signature);
    if (!signature || !jwtHs256Valide(signature, this.o.cleWebhook, this.maintenant())) return null;
    const reference = chaine(c.reference);
    const paiementId = chaine(c.external_reference);
    const statut = statutCampay(chaine(c.status));
    if (!reference || !paiementId || statut === 'en_attente') return null;
    const montant = montantEntier(c.amount);
    const raison =
      statut === 'echoue' ? (chaine(c.reason) ?? chaine(c.code) ?? 'REFUS_OPERATEUR') : undefined;
    return {
      paiementId,
      referenceAgregateur: reference,
      statut,
      ...(raison ? { raison } : {}),
      ...(montant !== undefined ? { montant } : {}),
    };
  }

  async lireStatut(referenceAgregateur: string): Promise<StatutFournisseur> {
    const c = await this.appel(
      'GET',
      `/api/transaction/${encodeURIComponent(referenceAgregateur)}/`,
    );
    const statut = statutCampay(chaine(c.status));
    return statut === 'echoue'
      ? { statut, raison: chaine(c.reason) ?? 'REFUS_OPERATEUR' }
      : { statut };
  }

  /**
   * CamPay n'a pas de route de remboursement : c'est un retrait (`POST /api/withdraw/`) vers le numéro
   * qui a payé, relu chez CamPay car nous ne le conservons pas. `external_reference` est idempotente.
   * Les retraits par API doivent être autorisés dans les réglages de l'application CamPay.
   */
  async rembourser(d: DemandeRemboursement) {
    const origine = await this.appel(
      'GET',
      `/api/transaction/${encodeURIComponent(d.referencePaiement)}/`,
    );
    const numero = chaine(origine.phone_number)?.replace(/^\+/, '');
    if (!numero || !/^237[0-9]{9}$/.test(numero))
      throw new Error('CamPay : numéro du payeur introuvable');
    return this.retirer(d.montant, numero, 'Remboursement', d.remboursementId);
  }

  lireStatutRemboursement(referenceAgregateur: string) {
    return this.lireStatut(referenceAgregateur);
  }

  /** Gain d'un livreur : retrait depuis le solde CamPay de la plateforme vers son numéro. */
  verser(d: DemandeVersement) {
    return this.retirer(
      d.montant,
      d.telephone.replace(/^\+/, ''),
      'Gain de livraison',
      d.referenceId,
    );
  }

  lireStatutVersement(referenceAgregateur: string) {
    return this.lireStatut(referenceAgregateur);
  }

  /** `POST /api/withdraw/` : la même `external_reference` renvoie le résultat de la première demande. */
  private async retirer(montant: number, numero: string, objet: string, referenceId: string) {
    const corps = await this.appel('POST', '/api/withdraw/', {
      amount: String(montant),
      to: numero,
      description: `${objet} Dschang Saveurs ${referenceId.slice(0, 8)}`,
      external_reference: referenceId,
    });
    const reference = chaine(corps.reference);
    if (!reference) throw new Error('CamPay : retrait sans référence');
    return { referenceAgregateur: reference };
  }

  private async appel(
    methode: string,
    chemin: string,
    corps?: unknown,
    reessai = true,
  ): Promise<Record<string, unknown>> {
    const jeton = await this.lireJeton();
    try {
      return await appelJson(this.http, this.urlBase + chemin, {
        method: methode,
        headers: { authorization: `Token ${jeton}`, 'content-type': 'application/json' },
        ...(corps !== undefined ? { body: corps } : {}),
      });
    } catch (e) {
      // Jeton expiré côté CamPay avant notre échéance : on en redemande un, une fois.
      if (reessai && /→ 401/.test((e as Error).message)) {
        this.jeton = undefined;
        return this.appel(methode, chemin, corps, false);
      }
      throw e;
    }
  }

  private async lireJeton(): Promise<string> {
    if (this.jeton && this.jeton.expire > this.maintenant()) return this.jeton.valeur;
    const c = await appelJson(this.http, `${this.urlBase}/api/token/`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: { username: this.o.utilisateur, password: this.o.motDePasse },
    });
    const valeur = chaine(c.token);
    if (!valeur) throw new Error('CamPay : jeton absent (identifiants invalides ?)');
    const duree = Number(c.expires_in) || 3600;
    // Marge d'une minute pour ne pas utiliser un jeton qui expire en route.
    this.jeton = { valeur, expire: this.maintenant() + Math.max(duree - 60, 30) * 1000 };
    return valeur;
  }
}

function statutCampay(s: string | undefined): StatutFournisseur['statut'] {
  switch ((s ?? '').toUpperCase()) {
    case 'SUCCESSFUL':
      return 'reussi';
    case 'FAILED':
    case 'CANCELLED':
    case 'CANCELED':
    case 'EXPIRED':
      return 'echoue';
    default:
      return 'en_attente';
  }
}

/** Vérifie un JWT HS256 (signature en temps constant, et `exp` s'il est présent). */
export function jwtHs256Valide(jwt: string, cle: string, maintenantMs = Date.now()): boolean {
  const parties = jwt.split('.');
  if (parties.length !== 3) return false;
  const [entete, charge, sig] = parties as [string, string, string];
  try {
    const e = JSON.parse(Buffer.from(entete, 'base64url').toString('utf8')) as { alg?: string };
    if (e.alg !== 'HS256') return false;
    const attendue = createHmac('sha256', cle).update(`${entete}.${charge}`).digest();
    const recue = Buffer.from(sig, 'base64url');
    if (recue.length !== attendue.length || !timingSafeEqual(recue, attendue)) return false;
    const p = JSON.parse(Buffer.from(charge, 'base64url').toString('utf8')) as { exp?: number };
    return typeof p.exp !== 'number' || p.exp * 1000 > maintenantMs;
  } catch {
    return false;
  }
}

/** Fabrique un JWT HS256 (tests et outils locaux). */
export function signerJwtHs256(charge: object, cle: string): string {
  const b = (o: object) => Buffer.from(JSON.stringify(o)).toString('base64url');
  const tete = `${b({ alg: 'HS256', typ: 'JWT' })}.${b(charge)}`;
  return `${tete}.${createHmac('sha256', cle).update(tete).digest('base64url')}`;
}
