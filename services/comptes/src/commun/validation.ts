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

export function emailEffacable(corps: Corps): string | null | undefined {
  return effacable(corps, 'email', () => email(corps));
}

export function motDePasse(corps: Corps, longueurMin: number, champ = 'motDePasse'): string {
  const v = corps[champ];
  // bcrypt ne prend en compte que 72 octets : au-delà, on refuse plutôt que de tronquer en silence.
  if (typeof v !== 'string' || v.length < longueurMin || Buffer.byteLength(v) > 72) {
    invalide(champ);
  }
  return v;
}

/** Version des conditions acceptée par la personne ; absente si elle n'a pas donné son accord. */
export function conditionsVersion(corps: Corps): string | undefined {
  return texteFacultatif(corps, 'conditionsVersion', 20);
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

/** Code de la liste, ou nom écrit à la main (option « Autre »). */
const QUARTIER = /^[\p{L}\p{N}][\p{L}\p{N} .'’()-]{1,39}$/u;
const IMAGE_PLATEFORME = /^\/api\/v1\/images\/[0-9a-f-]{36}$/i;

/**
 * Champ facultatif d'un PATCH : absent = inchangé, `null` ou `""` = effacé, sinon validé.
 */
function effacable<T>(corps: Corps, champ: string, lire: () => T): T | null | undefined {
  const x = corps[champ];
  if (x === undefined) return undefined;
  if (x === null || x === '') return null;
  return lire();
}

/** Photo : URL https, ou image servie par la plateforme (`/api/v1/images/<id>`). */
export function photoEffacable(corps: Corps, champ = 'photoUrl'): string | null | undefined {
  return effacable(corps, champ, () => {
    const x = corps[champ];
    if (typeof x !== 'string' || x.length > 500) invalide(champ);
    if (IMAGE_PLATEFORME.test(x)) return x;
    try {
      if (new URL(x).protocol === 'https:') return x;
    } catch {
      /* invalide plus bas */
    }
    return invalide(champ);
  });
}

export function quartierEffacable(corps: Corps): string | null | undefined {
  return effacable(corps, 'quartier', () => {
    const x = corps.quartier;
    if (typeof x !== 'string' || !QUARTIER.test(x)) invalide('quartier');
    return x;
  });
}

export function texteEffacable(corps: Corps, champ: string, max = 200): string | null | undefined {
  return effacable(corps, champ, () => texte(corps, champ, max));
}

export function telephoneEffacable(corps: Corps): string | null | undefined {
  return effacable(corps, 'telephone', () => telephone(corps));
}
