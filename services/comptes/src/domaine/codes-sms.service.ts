import { Inject, Injectable } from '@nestjs/common';
import { createHmac, randomInt } from 'node:crypto';
import type { Langue } from '@resto/contracts';
import { ErreurMetier } from '../commun/erreurs.js';
import { DUREES, LIMITES } from '../config.js';
import { ENVOYEUR_SMS, STOCKAGE_CODES, type EnvoyeurSms, type StockageCodes } from './modele.js';

export const SECRET_CODES = Symbol('SECRET_CODES');

/**
 * Codes SMS à 6 chiffres : valables 5 min, 3 envois max par numéro et par 15 min,
 * 5 essais max par code. Seul un HMAC du code est stocké.
 */
@Injectable()
export class CodesSmsService {
  constructor(
    @Inject(STOCKAGE_CODES) private readonly stockage: StockageCodes,
    @Inject(ENVOYEUR_SMS) private readonly envoyeur: EnvoyeurSms,
    @Inject(SECRET_CODES) private readonly secret: string,
  ) {}

  private hash(telephone: string, code: string): string {
    return createHmac('sha256', this.secret).update(`${telephone}:${code}`).digest('hex');
  }

  async demander(telephone: string, langue: Langue = 'fr'): Promise<void> {
    const envois = await this.stockage.compterEnvoi(telephone, DUREES.FENETRE_ENVOIS_S);
    if (envois > LIMITES.ENVOIS_PAR_FENETRE) throw new ErreurMetier('TROP_DE_DEMANDES');

    const code = randomInt(0, 1_000_000).toString().padStart(6, '0');
    await this.stockage.enregistrer(telephone, this.hash(telephone, code), DUREES.CODE_S);
    const texte =
      langue === 'en'
        ? `Dschang Resto: your code is ${code}. Valid for 5 minutes.`
        : `Dschang Resto : votre code est ${code}. Valable 5 minutes.`;
    try {
      await this.envoyeur.envoyer(telephone, texte);
    } catch {
      // Fournisseur SMS en panne : le code n'est pas parti, on le dit (503) plutôt que 500.
      throw new ErreurMetier('SERVICE_INDISPONIBLE');
    }
  }

  /** Vérifie le code sans le consommer : l'appelant appelle `consommer` une fois le compte ouvert. */
  async verifier(telephone: string, code: string): Promise<void> {
    const r = await this.stockage.essayer(
      telephone,
      this.hash(telephone, code),
      LIMITES.ESSAIS_PAR_CODE,
    );
    if (r === 'absent') throw new ErreurMetier('CODE_EXPIRE');
    if (r === 'bloque') throw new ErreurMetier('TROP_D_ESSAIS');
    if (r === 'invalide') throw new ErreurMetier('CODE_INVALIDE');
  }

  consommer(telephone: string): Promise<void> {
    return this.stockage.supprimer(telephone);
  }
}
