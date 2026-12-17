/** Numéro lisible d'une commande, propre à chaque restaurant : 42 → `DR-0042`. */
export function formaterNumero(sequence: number): string {
  return `DR-${String(sequence).padStart(4, '0')}`;
}
