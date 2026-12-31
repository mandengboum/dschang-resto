/** Texte sans accents ni majuscules : « Ndolé » et « ndole » se valent. */
export function normaliser(texte: string): string {
  return texte
    .normalize('NFD')
    .replace(/\p{M}/gu, '')
    .toLowerCase()
    .replace(/œ/g, 'oe')
    .replace(/æ/g, 'ae')
    .replace(/ß/g, 'ss')
    .replace(/[’‘]/g, "'");
}

/** Quartier écrit à la main (option « Autre ») : 2 à 40 caractères, commençant par une lettre ou un chiffre. */
const QUARTIER_LIBRE = /^[\p{L}\p{N}][\p{L}\p{N} .'’()-]{1,39}$/u;

/** Nom de quartier propre (espaces réduits, majuscule au début), ou `undefined` s'il est refusé. */
export function quartierLibre(texte: string): string | undefined {
  const t = texte.trim().replace(/\s+/g, ' ');
  return QUARTIER_LIBRE.test(t) ? t[0]!.toUpperCase() + t.slice(1) : undefined;
}

/** À partir de cette ressemblance, un nom mal orthographié est quand même trouvé. */
export const SEUIL_RESSEMBLANCE = 0.6;

/** Suites de trois lettres de chaque mot, bords compris (« riz » : `␣␣r`, `␣ri`, `riz`, `iz␣`). */
function trigrammes(normalise: string): string[] {
  return (normalise.match(/[\p{L}\p{N}]+/gu) ?? []).flatMap((mot) => {
    const m = `  ${mot} `;
    return Array.from({ length: m.length - 2 }, (_, i) => m.slice(i, i + 3));
  });
}

/**
 * Ressemblance de 0 à 1 entre la recherche et la partie du nom qui lui ressemble le plus, fautes de
 * frappe comprises (même calcul que `word_similarity` de PostgreSQL). Textes déjà normalisés.
 */
export function ressemblance(recherche: string, nom: string): number {
  const cherches = new Set(trigrammes(recherche));
  const suite = trigrammes(nom);
  let meilleure = 0;
  for (let debut = 0; debut < suite.length; debut++) {
    if (!cherches.has(suite[debut]!)) continue;
    const vus = new Set<string>();
    let communs = 0;
    for (let fin = debut; fin < suite.length; fin++) {
      const t = suite[fin]!;
      if (vus.has(t)) continue;
      vus.add(t);
      if (!cherches.has(t)) continue;
      communs++;
      meilleure = Math.max(meilleure, communs / (cherches.size + vus.size - communs));
    }
  }
  return meilleure;
}
