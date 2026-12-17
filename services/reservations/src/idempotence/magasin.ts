/** Réponse conservée pour une clé d'idempotence (24 h, règle 5). */
export interface ReponseConservee {
  empreinte: string;
  statut: number;
  corps: unknown;
}

export type EtatCle =
  | { etat: 'reserve' }
  | { etat: 'en_cours'; empreinte: string }
  | ({ etat: 'termine' } & ReponseConservee);

export interface MagasinIdempotence {
  /**
   * Prend la clé si elle est libre (renvoie `{ etat: 'reserve' }`),
   * sinon renvoie ce qu'elle contient : demande en cours, ou réponse déjà conservée.
   */
  prendre(cle: string, empreinte: string): Promise<EtatCle>;
  conserver(cle: string, reponse: ReponseConservee): Promise<void>;
  liberer(cle: string): Promise<void>;
}

export const MAGASIN_IDEMPOTENCE = Symbol('MAGASIN_IDEMPOTENCE');
export const DUREE_IDEMPOTENCE_S = 24 * 60 * 60;
/** Une demande « en cours » qui n'a jamais abouti (processus tué) libère la clé après ce délai. */
export const DUREE_EN_COURS_S = 60;

/** Magasin en mémoire, pour les tests et le développement sans Redis. */
export class MagasinIdempotenceMemoire implements MagasinIdempotence {
  private readonly valeurs = new Map<string, EtatCle>();

  async prendre(cle: string, empreinte: string): Promise<EtatCle> {
    const existante = this.valeurs.get(cle);
    if (existante) return existante;
    this.valeurs.set(cle, { etat: 'en_cours', empreinte });
    return { etat: 'reserve' };
  }

  async conserver(cle: string, reponse: ReponseConservee) {
    this.valeurs.set(cle, { etat: 'termine', ...reponse });
  }

  async liberer(cle: string) {
    this.valeurs.delete(cle);
  }
}
