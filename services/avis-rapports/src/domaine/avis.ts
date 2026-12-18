/**
 * Nom affiché sous un avis : prénom et initiale du nom (« Amina Ngo Bassa » → « Amina N. »).
 * Un nom d'un seul mot reste tel quel ; un nom vide donne `undefined`.
 */
export function nomAffiche(nom: string | undefined | null): string | undefined {
  const mots = (nom ?? '').trim().split(/\s+/).filter(Boolean);
  if (mots.length === 0) return undefined;
  const [prenom, ...reste] = mots;
  if (reste.length === 0) return prenom;
  const initiale = [...reste[0]!][0]!.toLocaleUpperCase('fr');
  return `${prenom} ${initiale}.`;
}

/** Moyenne affichée : une décimale, 0 sans avis. */
export function arrondirMoyenne(moyenne: number | string | null | undefined): number {
  const n = Number(moyenne ?? 0);
  return Number.isFinite(n) ? Math.round(n * 10) / 10 : 0;
}
