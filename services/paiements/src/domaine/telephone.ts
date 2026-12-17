/** Numéro camerounais au format E.164, comme `Telephone` dans l'OpenAPI. */
export const FORMAT_TELEPHONE = /^\+237[0-9]{9}$/;

/**
 * Seule donnée Mobile Money conservée : le numéro masqué, ex. `+237690120123` → `6****0123`.
 * Garde le premier chiffre (opérateur) et les quatre derniers (reconnaissance par le client).
 */
export function masquerTelephone(telephone: string): string {
  const local = telephone.replace(/^\+237/, '');
  if (local.length < 5) return '*'.repeat(local.length);
  return local[0] + '*'.repeat(local.length - 5) + local.slice(-4);
}
