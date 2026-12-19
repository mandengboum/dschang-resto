import {
  createCipheriv,
  createDecipheriv,
  createHash,
  randomBytes,
  randomInt,
  timingSafeEqual,
} from 'node:crypto';

/** Nombre de codes faux acceptés avant 429 `TROP_D_ESSAIS_CODE`. */
export const ESSAIS_CODE_MAX = 5;

const CLE_DEV = 'cle-de-developpement-livraisons-ne-pas-utiliser-en-production';

/**
 * Clé AES-256 tirée de `LIVRAISONS_CLE_CODE` (n'importe quelle chaîne, hachée en 32 octets).
 * En production (`NODE_ENV=production`), la variable est obligatoire : le service refuse de démarrer sans elle.
 * Ailleurs, une clé de développement est utilisée et un avertissement est journalisé au démarrage.
 */
export function cleDepuisEnv(
  valeur = process.env.LIVRAISONS_CLE_CODE,
  environnement = process.env.NODE_ENV,
): { cle: Buffer; dev: boolean } {
  const fournie = valeur?.trim();
  if (!fournie && environnement === 'production') {
    throw new Error(
      'LIVRAISONS_CLE_CODE est obligatoire en production : le service Livraisons refuse de démarrer sans clé de chiffrement des codes de remise.',
    );
  }
  return {
    cle: createHash('sha256')
      .update(fournie || CLE_DEV)
      .digest(),
    dev: !fournie,
  };
}

/** Code de remise à 4 chiffres, tiré au hasard (0000 à 9999). */
export function genererCode(): string {
  return String(randomInt(0, 10_000)).padStart(4, '0');
}

/**
 * Chiffre le code en AES-256-GCM (`iv:tag:texte` en base64). Décision du lead : un code à 4 chiffres
 * se force en 10 000 essais, donc pas de hachage ; la protection réelle est la limite de 5 essais.
 * Le `courseId` est lié au chiffré (données authentifiées) : un chiffré recopié sur une autre course est refusé.
 */
export function chiffrerCode(code: string, courseId: string, cle: Buffer): string {
  const iv = randomBytes(12);
  const c = createCipheriv('aes-256-gcm', cle, iv);
  c.setAAD(Buffer.from(courseId));
  const texte = Buffer.concat([c.update(code, 'utf8'), c.final()]);
  return [iv, c.getAuthTag(), texte].map((b) => b.toString('base64')).join(':');
}

export function dechiffrerCode(chiffre: string, courseId: string, cle: Buffer): string {
  const [iv, tag, texte] = chiffre.split(':').map((p) => Buffer.from(p, 'base64'));
  if (!iv || !tag || !texte) throw new Error('Code chiffré illisible');
  const d = createDecipheriv('aes-256-gcm', cle, iv);
  d.setAAD(Buffer.from(courseId));
  d.setAuthTag(tag);
  return Buffer.concat([d.update(texte), d.final()]).toString('utf8');
}

/** Comparaison en temps constant du code saisi (4 chiffres, déjà validé) et du code déchiffré. */
export function codeCorrect(saisi: string, attendu: string): boolean {
  const a = Buffer.from(saisi);
  const b = Buffer.from(attendu);
  return a.length === b.length && timingSafeEqual(a, b);
}
