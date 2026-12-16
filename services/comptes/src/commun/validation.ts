import type { Langue } from '@resto/contracts';
import { ErreurMetier } from './erreurs.js';

// Validation minimale des corps, alignée sur packages/contracts/openapi/api-v1.yaml.
// Toute erreur de saisie renvoie 400 VALIDATION avec le champ fautif dans `details`.

const TELEPHONE = /^\+237[0-9]{9}$/;
const CODE_SMS = /^[0-9]{6}$/;
// Volontairement simple : l'adresse est confirmée par l'usage, pas par une regex.
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

export type Corps = Record<string, unknown>;

export function corpsObjet(corps: unknown): Corps {
  if (typeof corps !== 'object' || corps === null || Array.isArray(corps)) {
    throw new ErreurMetier('VALIDATION', { champ: 'corps' });
  }
  return corps as Corps;
}

function invalide(champ: string): never {
  throw new ErreurMetier('VALIDATION', { champ });
}

export function texte(corps: Corps, champ: string, max = 200): string {
  const v = corps[champ];
  if (typeof v !== 'string' || v.trim() === '' || v.length > max) invalide(champ);
  return v.trim();
}

export function texteFacultatif(corps: Corps, champ: string, max = 200): string | undefined {
  return corps[champ] === undefined ? undefined : texte(corps, champ, max);
}

export function telephone(corps: Corps, champ = 'telephone'): string {
  const v = corps[champ];
  if (typeof v !== 'string' || !TELEPHONE.test(v)) invalide(champ);
  return v;
}

export function telephoneFacultatif(corps: Corps, champ = 'telephone'): string | undefined {
  return corps[champ] === undefined ? undefined : telephone(corps, champ);
}

export function codeSms(corps: Corps): string {
  const v = corps.code;
  if (typeof v !== 'string' || !CODE_SMS.test(v)) invalide('code');
  return v;
}

export function email(corps: Corps): string {
  const v = corps.email;
  if (typeof v !== 'string' || v.length > 254 || !EMAIL.test(v.trim())) invalide('email');
  return v.trim().toLowerCase();
}

export function motDePasse(corps: Corps, longueurMin: number): string {
  const v = corps.motDePasse;
  // bcrypt ne prend en compte que 72 octets : au-delà, on refuse plutôt que de tronquer en silence.
  if (typeof v !== 'string' || v.length < longueurMin || Buffer.byteLength(v) > 72) {
    invalide('motDePasse');
  }
  return v;
}

export function roleInscription(corps: Corps): 'client' | 'restaurateur' {
  const v = corps.role ?? 'client';
  if (v !== 'client' && v !== 'restaurateur') invalide('role');
  return v;
}

export function langueFacultative(corps: Corps): Langue | undefined {
  const v = corps.langue;
  if (v === undefined) return undefined;
  if (v !== 'fr' && v !== 'en') invalide('langue');
  return v;
}
