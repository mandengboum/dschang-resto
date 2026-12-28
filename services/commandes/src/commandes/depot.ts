import { Injectable } from '@nestjs/common';
import type {
  IsoDateTime,
  StatutCourse,
  ModeCommande,
  ModePaiement,
  MontantXaf,
  StatutCommande,
  StatutPaiementCommande,
} from '@resto/contracts';
import type pg from 'pg';
import { Base } from '../db/base.js';
import { formaterNumero } from '../domaine/numero.js';
import type { LigneFigee } from '../domaine/prix.js';

export interface Livraison {
  quartier: string;
  adresse: string;
  indications?: string;
  telephone: string;
  position?: { lat: number; lng: number };
}

/** Objet `Commande` de l'OpenAPI. */
export interface Commande {
  id: string;
  numero: string;
  restaurantId: string;
  restaurantNom: string;
  clientId: string;
  mode: ModeCommande;
  modePaiement: ModePaiement;
  statutPaiement: StatutPaiementCommande;
  statut: StatutCommande;
  lignes: LigneFigee[];
  sousTotal: MontantXaf;
  fraisLivraison: MontantXaf;
  total: MontantXaf;
  livraison?: Livraison;
  table?: string;
  historique: { statut: StatutCommande; le: IsoDateTime; motif?: string }[];
  creeLe: IsoDateTime;
}

/** Course de livraison suivie d'après `livraisons.course.statut_change` (sprint 2). */
export interface CourseSuivie {
  courseId: string;
  livreurId?: string;
  statut: StatutCourse;
}

/** Commande en base, avec ce que l'API ne montre pas (commission, course). */
export interface CommandeStockee extends Commande {
  commission: MontantXaf;
  course?: CourseSuivie;
}

export interface NouvelleCommande {
  id: string;
  restaurantId: string;
  restaurantNom: string;
  clientId: string;
  mode: ModeCommande;
  modePaiement: ModePaiement;
  statutPaiement: StatutPaiementCommande;
  lignes: LigneFigee[];
  sousTotal: MontantXaf;
  fraisLivraison: MontantXaf;
  total: MontantXaf;
  commission: MontantXaf;
  livraison?: Livraison;
  table?: string;
}

interface LigneSql {
  id: string;
  numero: string;
  restaurant_id: string;
  restaurant_nom: string;
  client_id: string;
  mode: ModeCommande;
  mode_paiement: ModePaiement;
  statut_paiement: StatutPaiementCommande;
  statut: StatutCommande;
  sous_total: number;
  frais_livraison: number;
  total: number;
  commission: number;
  livraison: Livraison | null;
  table_numero: string | null;
  course_id: string | null;
  livreur_id: string | null;
  statut_course: StatutCourse | null;
  cree_le: Date;
}

type Executeur = pg.Pool | pg.PoolClient;

/** Retire la commission : l'objet `Commande` de l'API ne l'expose pas. */
export function versApi(c: CommandeStockee): Commande {
  const { commission: _commission, course: _course, ...commande } = c;
  return commande;
}

@Injectable()
export class DepotCommandes {
  constructor(readonly base: Base) {}

  /** Prochain numéro du restaurant ; verrouille son compteur jusqu'à la fin de la transaction. */
  async prochaineSequence(c: pg.PoolClient, restaurantId: string): Promise<number> {
    const { rows } = await c.query<{ dernier: number }>(
      `INSERT INTO compteurs_numeros (restaurant_id, dernier) VALUES ($1, 1)
       ON CONFLICT (restaurant_id) DO UPDATE SET dernier = compteurs_numeros.dernier + 1
       RETURNING dernier`,
      [restaurantId],
    );
    return rows[0]!.dernier;
  }

  async inserer(c: pg.PoolClient, n: NouvelleCommande, parUtilisateurId: string) {
    const sequence = await this.prochaineSequence(c, n.restaurantId);
    await c.query(
      `INSERT INTO commandes (id, restaurant_id, sequence, numero, restaurant_nom, client_id, mode,
         mode_paiement, statut_paiement, statut, sous_total, frais_livraison, total, commission,
         livraison, table_numero)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, 'recue', $10, $11, $12, $13, $14, $15)`,
      [
        n.id,
        n.restaurantId,
        sequence,
        formaterNumero(sequence),
        n.restaurantNom,
        n.clientId,
        n.mode,
        n.modePaiement,
        n.statutPaiement,
        n.sousTotal,
        n.fraisLivraison,
        n.total,
        n.commission,
        n.livraison ? JSON.stringify(n.livraison) : null,
        n.table ?? null,
      ],
    );
    for (const [rang, l] of n.lignes.entries()) {
      await c.query(
        `INSERT INTO lignes_commande (commande_id, rang, plat_id, nom, prix_unitaire, quantite, note)
         VALUES ($1, $2, $3, $4, $5, $6, $7)`,
        [n.id, rang, l.platId, l.nom, l.prixUnitaire, l.quantite, l.note ?? null],
      );
    }
    await this.historiser(c, n.id, null, 'recue', parUtilisateurId);
    return (await this.lire(n.id, c))!;
  }

  async historiser(
    c: pg.PoolClient,
    commandeId: string,
    ancien: StatutCommande | null,
    nouveau: StatutCommande,
    parUtilisateurId: string,
    motif?: string,
  ) {
    await c.query(
      `INSERT INTO historique_statuts (commande_id, ancien, nouveau, par_utilisateur_id, motif)
       VALUES ($1, $2, $3, $4, $5)`,
      [commandeId, ancien, nouveau, parUtilisateurId, motif ?? null],
    );
  }

  async changerStatut(c: pg.PoolClient, id: string, statut: StatutCommande) {
    await c.query('UPDATE commandes SET statut = $2, modifie_le = now() WHERE id = $1', [
      id,
      statut,
    ]);
  }

  async changerStatutPaiement(c: pg.PoolClient, id: string, statut: StatutPaiementCommande) {
    await c.query('UPDATE commandes SET statut_paiement = $2, modifie_le = now() WHERE id = $1', [
      id,
      statut,
    ]);
  }

  async enregistrerCourse(c: pg.PoolClient, id: string, course: CourseSuivie) {
    await c.query(
      `UPDATE commandes SET course_id = $2, livreur_id = $3, statut_course = $4, modifie_le = now()
       WHERE id = $1`,
      [id, course.courseId, course.livreurId ?? null, course.statut],
    );
  }

  /** Dernière commande `livree` ou `servie` du client dans ce restaurant (avis). */
  async derniereCommandeTerminee(clientId: string, restaurantId: string) {
    const { rows } = await this.base.pool.query<{ id: string }>(
      `SELECT id FROM commandes
       WHERE client_id = $1 AND restaurant_id = $2 AND statut IN ('livree', 'servie')
       ORDER BY cree_le DESC LIMIT 1`,
      [clientId, restaurantId],
    );
    return rows[0]?.id ?? null;
  }

  /** Livraisons `non_remise` retenues contre le client. */
  async compterSignalements(clientId: string): Promise<number> {
    const { rows } = await this.base.pool.query<{ n: number }>(
      `SELECT count(*)::int AS n FROM commandes
       WHERE client_id = $1 AND statut = 'non_remise' AND NOT signalement_annule`,
      [clientId],
    );
    return rows[0]!.n;
  }

  async annulerSignalement(c: pg.PoolClient, commandeId: string) {
    await c.query(
      'UPDATE commandes SET signalement_annule = true, modifie_le = now() WHERE id = $1',
      [commandeId],
    );
  }

  /** Commandes non terminées où l'utilisateur est client ou livreur, ou d'un des restaurants donnés. */
  async compterEnCours(utilisateurId: string, restaurantIds: readonly string[]): Promise<number> {
    const { rows } = await this.base.pool.query<{ n: number }>(
      `SELECT count(*)::int AS n FROM commandes
       WHERE statut NOT IN ('refusee', 'livree', 'servie', 'annulee', 'non_remise')
         AND (client_id = $1 OR restaurant_id = ANY ($2::uuid[])
              OR (livreur_id = $1 AND statut_course IN ('proposee', 'acceptee', 'recuperee')))`,
      [utilisateurId, restaurantIds],
    );
    return rows[0]!.n;
  }

  /**
   * Compte supprimé : les commandes du client restent pour la comptabilité (articles, montants,
   * quartier), sans adresse, téléphone, position ni note.
   */
  async anonymiserClient(c: pg.PoolClient, clientId: string): Promise<void> {
    await c.query(
      `UPDATE lignes_commande SET note = NULL
       WHERE note IS NOT NULL AND commande_id IN (SELECT id FROM commandes WHERE client_id = $1)`,
      [clientId],
    );
    await c.query(
      `UPDATE commandes
       SET livraison = jsonb_build_object('quartier', livraison->'quartier', 'adresse', '', 'telephone', ''),
           modifie_le = now()
       WHERE client_id = $1 AND livraison IS NOT NULL`,
      [clientId],
    );
  }

  /** `verrouiller` : `FOR UPDATE`, à utiliser dans une transaction. */
  async lire(id: string, e: Executeur = this.base.pool, verrouiller = false) {
    const { rows } = await e.query<LigneSql>(
      `SELECT * FROM commandes WHERE id = $1${verrouiller ? ' FOR UPDATE' : ''}`,
      [id],
    );
    return rows[0] ? (await this.completer(rows, e))[0]! : null;
  }

  async listerParClient(clientId: string, page: number, taillePage: number) {
    const [{ rows }, compte] = await Promise.all([
      this.base.pool.query<LigneSql>(
        `SELECT * FROM commandes WHERE client_id = $1
         ORDER BY cree_le DESC, id LIMIT $2 OFFSET $3`,
        [clientId, taillePage, (page - 1) * taillePage],
      ),
      this.base.pool.query<{ total: string }>(
        'SELECT count(*) AS total FROM commandes WHERE client_id = $1',
        [clientId],
      ),
    ]);
    return {
      elements: await this.completer(rows),
      total: Number(compte.rows[0]!.total),
    };
  }

  async listerParRestaurant(
    restaurantId: string,
    filtres: { statuts?: StatutCommande[]; debut?: Date; fin?: Date },
  ) {
    const conditions = ['restaurant_id = $1'];
    const valeurs: unknown[] = [restaurantId];
    if (filtres.statuts?.length) {
      valeurs.push(filtres.statuts);
      conditions.push(`statut = ANY($${valeurs.length})`);
    }
    if (filtres.debut && filtres.fin) {
      valeurs.push(filtres.debut, filtres.fin);
      conditions.push(`cree_le >= $${valeurs.length - 1} AND cree_le < $${valeurs.length}`);
    }
    const { rows } = await this.base.pool.query<LigneSql>(
      `SELECT * FROM commandes WHERE ${conditions.join(' AND ')}
       ORDER BY cree_le DESC, id LIMIT 500`,
      valeurs,
    );
    return this.completer(rows);
  }

  /** Toutes les commandes (admin), plus récentes d'abord, avec filtres et pagination. */
  async listerAdmin(
    filtres: { statuts?: StatutCommande[]; restaurantId?: string; debut?: Date; fin?: Date },
    page: number,
    taillePage: number,
  ) {
    const conditions: string[] = [];
    const valeurs: unknown[] = [];
    if (filtres.statuts?.length) {
      valeurs.push(filtres.statuts);
      conditions.push(`statut = ANY($${valeurs.length})`);
    }
    if (filtres.restaurantId) {
      valeurs.push(filtres.restaurantId);
      conditions.push(`restaurant_id = $${valeurs.length}`);
    }
    if (filtres.debut) {
      valeurs.push(filtres.debut);
      conditions.push(`cree_le >= $${valeurs.length}`);
    }
    if (filtres.fin) {
      valeurs.push(filtres.fin);
      conditions.push(`cree_le < $${valeurs.length}`);
    }
    const ou = conditions.length ? `WHERE ${conditions.join(' AND ')}` : '';
    const [{ rows }, compte] = await Promise.all([
      this.base.pool.query<LigneSql>(
        `SELECT * FROM commandes ${ou}
         ORDER BY cree_le DESC, id LIMIT $${valeurs.length + 1} OFFSET $${valeurs.length + 2}`,
        [...valeurs, taillePage, (page - 1) * taillePage],
      ),
      this.base.pool.query<{ total: string }>(
        `SELECT count(*) AS total FROM commandes ${ou}`,
        valeurs,
      ),
    ]);
    return { elements: await this.completer(rows), total: Number(compte.rows[0]!.total) };
  }

  /** Ajoute lignes et historique à des commandes lues, en deux requêtes. */
  private async completer(rows: LigneSql[], e: Executeur = this.base.pool) {
    if (rows.length === 0) return [];
    const ids = rows.map((r) => r.id);
    // Requêtes l'une après l'autre : `e` peut être un client de transaction, qui n'en exécute qu'une à la fois.
    const lignes = await e.query<{
      commande_id: string;
      plat_id: string;
      nom: string;
      prix_unitaire: number;
      quantite: number;
      note: string | null;
    }>(
      `SELECT commande_id, plat_id, nom, prix_unitaire, quantite, note FROM lignes_commande
         WHERE commande_id = ANY($1) ORDER BY commande_id, rang`,
      [ids],
    );
    const historique = await e.query<{
      commande_id: string;
      nouveau: StatutCommande;
      le: Date;
      motif: string | null;
    }>(
      `SELECT commande_id, nouveau, le, motif FROM historique_statuts
         WHERE commande_id = ANY($1) ORDER BY commande_id, id`,
      [ids],
    );
    return rows.map((r): CommandeStockee => ({
      id: r.id,
      numero: r.numero,
      restaurantId: r.restaurant_id,
      restaurantNom: r.restaurant_nom,
      clientId: r.client_id,
      mode: r.mode,
      modePaiement: r.mode_paiement,
      statutPaiement: r.statut_paiement,
      statut: r.statut,
      lignes: lignes.rows
        .filter((l) => l.commande_id === r.id)
        .map((l) => ({
          platId: l.plat_id,
          nom: l.nom,
          prixUnitaire: l.prix_unitaire,
          quantite: l.quantite,
          ...(l.note ? { note: l.note } : {}),
        })),
      sousTotal: r.sous_total,
      fraisLivraison: r.frais_livraison,
      total: r.total,
      commission: r.commission,
      ...(r.livraison ? { livraison: r.livraison } : {}),
      ...(r.table_numero ? { table: r.table_numero } : {}),
      ...(r.course_id && r.statut_course
        ? {
            course: {
              courseId: r.course_id,
              statut: r.statut_course,
              ...(r.livreur_id ? { livreurId: r.livreur_id } : {}),
            },
          }
        : {}),
      historique: historique.rows
        .filter((h) => h.commande_id === r.id)
        .map((h) => ({
          statut: h.nouveau,
          le: h.le.toISOString(),
          ...(h.motif ? { motif: h.motif } : {}),
        })),
      creeLe: r.cree_le.toISOString(),
    }));
  }

  /**
   * Marque un événement reçu comme traité. Renvoie `false` s'il l'était déjà (doublon à ignorer).
   */
  async marquerTraite(c: pg.PoolClient, id: string, sujet: string): Promise<boolean> {
    const { rowCount } = await c.query(
      'INSERT INTO evenements_traites (id, sujet) VALUES ($1, $2) ON CONFLICT DO NOTHING',
      [id, sujet],
    );
    return rowCount === 1;
  }
}
