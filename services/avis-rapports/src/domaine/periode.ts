import { ErreurMetier } from '../http/erreurs.js';
import { estDateValide } from '../http/validation.js';
import { nombreDeJours } from './temps.js';

export const PERIODE_MAX_JOURS = 366;

export interface Periode {
  du: string;
  au: string;
}

/**
 * `du` et `au` sont des journées locales de Dschang, incluses toutes les deux.
 * Manquantes ou mal formées : 400 `VALIDATION` ; `au` avant `du` : 400 `PERIODE_INVALIDE` ;
 * plus de 366 jours : 400 `PERIODE_TROP_LONGUE`.
 */
export function lirePeriode(du: unknown, au: unknown): Periode {
  const champs: Record<string, string> = {};
  if (typeof du !== 'string' || !estDateValide(du)) champs.du = 'date AAAA-MM-JJ attendue';
  if (typeof au !== 'string' || !estDateValide(au)) champs.au = 'date AAAA-MM-JJ attendue';
  if (Object.keys(champs).length) throw new ErreurMetier('VALIDATION', { champs });
  const p = { du: du as string, au: au as string };
  const jours = nombreDeJours(p.du, p.au);
  if (jours < 1) throw new ErreurMetier('PERIODE_INVALIDE');
  if (jours > PERIODE_MAX_JOURS) {
    throw new ErreurMetier('PERIODE_TROP_LONGUE', { maxJours: PERIODE_MAX_JOURS, jours });
  }
  return p;
}
