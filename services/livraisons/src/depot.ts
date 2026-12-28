import { Injectable } from '@nestjs/common';
import type {
  ModePaiement,
  StatutCollaboration,
  StatutCourse,
  StatutLivreur,
  TypeLivreur,
} from '@resto/contracts';
import type pg from 'pg';
import { Base } from './db/base.js';
import type { InfosLivraison } from './externe/sources.js';

type Executeur = pg.Pool | pg.PoolClient;

export interface Livreur {
  id: string;
  nom: string;
  telephone: string;
  type: TypeLivreur;
  statut: StatutLivreur;
  disponible: boolean;
  moyen?: string;
  pieceIdentiteUrl?: string;
  photoUrl?: string;
  /** Codes des quartiers où le livreur accepte des courses. */
  zones?: string[];
  dossier?: DossierLivreur;
  restaurantId?: string;
  motif?: string;
  creeLe: string;
}

/** Informations privées du livreur : visibles de lui-même et des admins seulement. */
export interface DossierLivreur {
  /** Numéro de la carte nationale d'identité (CNI) ou du passeport. */
  numeroCni?: string;
  /** Numéro du permis de conduire (moto : catégorie A ; voiture : B). */
  numeroPermis?: string;
  /** Immatriculation de la moto ou de la voiture (carte grise). */
  immatriculation?: string;
  /** Compte Mobile Money où le livreur reçoit ses gains. */
  mobileMoney?: { operateur: 'mtn' | 'orange'; numero: string };
  contactUrgence?: { nom: string; telephone: string };
}

export interface Collaboration {
  id: string;
  livreurId: string;
  livreurNom: string;
  restaurantId: string;
  restaurantNom?: string;
  statut: StatutCollaboration;
  message?: string;
  creeLe: string;
}

export type AdresseLivraison = InfosLivraison['livraison'];

export interface Course {
  id: string;
  commandeId: string;
  restaurantId: string;
  restaurantNom?: string;
  clientId: string;
  livreurId?: string;
  livreurNom?: string;
  livreurTelephone?: string;
  statut: StatutCourse;
  modePaiement: ModePaiement;
  fraisLivraison: number;
  aEncaisser: number;
  especesEncaissees?: number;
  livraison?: AdresseLivraison;
  /** Dernière position envoyée par le livreur, pendant la course seulement. */
  positionLivreur?: { lat: number; lng: number; le: string };
  codeChiffre: string;
  essaisCode: number;
  livreeLe?: string;
  nonRemiseLe?: string;
  creeLe: string;
}

const iso = (d: Date | null) => (d ? d.toISOString() : undefined);

function livreurDepuis(r: Record<string, any>): Livreur {
  return {
    id: r.id,
    nom: r.nom,
    telephone: r.telephone,
    type: r.type,
    statut: r.statut,
    disponible: r.disponible,
    ...(r.moyen ? { moyen: r.moyen } : {}),
    ...(r.piece_identite_url ? { pieceIdentiteUrl: r.piece_identite_url } : {}),
    ...(r.photo_url ? { photoUrl: r.photo_url } : {}),
    ...(r.zones?.length ? { zones: r.zones } : {}),
    ...(r.dossier && Object.keys(r.dossier).length ? { dossier: r.dossier } : {}),
    ...(r.restaurant_id ? { restaurantId: r.restaurant_id } : {}),
    ...(r.motif ? { motif: r.motif } : {}),
    creeLe: iso(r.cree_le)!,
  };
}

function collaborationDepuis(r: Record<string, any>): Collaboration {
  return {
    id: r.id,
    livreurId: r.livreur_id,
    livreurNom: r.livreur_nom,
    restaurantId: r.restaurant_id,
    ...(r.restaurant_nom ? { restaurantNom: r.restaurant_nom } : {}),
    statut: r.statut,
    ...(r.message ? { message: r.message } : {}),
    creeLe: iso(r.cree_le)!,
  };
}

function courseDepuis(r: Record<string, any>): Course {
  return {
    id: r.id,
    commandeId: r.commande_id,
    restaurantId: r.restaurant_id,
    ...(r.restaurant_nom ? { restaurantNom: r.restaurant_nom } : {}),
    clientId: r.client_id,
    ...(r.livreur_id ? { livreurId: r.livreur_id } : {}),
    ...(r.livreur_nom ? { livreurNom: r.livreur_nom } : {}),
    ...(r.livreur_telephone ? { livreurTelephone: r.livreur_telephone } : {}),
    statut: r.statut,
    modePaiement: r.mode_paiement,
    fraisLivraison: r.frais_livraison,
    aEncaisser: r.a_encaisser,
    ...(r.especes_encaissees !== null ? { especesEncaissees: r.especes_encaissees } : {}),
    ...(r.livraison ? { livraison: r.livraison } : {}),
    ...(r.livreur_position_le
      ? {
          positionLivreur: {
            lat: r.livreur_lat,
            lng: r.livreur_lng,
            le: iso(r.livreur_position_le)!,
          },
        }
      : {}),
    codeChiffre: r.code_chiffre,
    essaisCode: r.essais_code,
    ...(r.livree_le ? { livreeLe: iso(r.livree_le) } : {}),
    ...(r.non_remise_le ? { nonRemiseLe: iso(r.non_remise_le) } : {}),
    creeLe: iso(r.cree_le)!,
  };
}

const SELECT_COLLABORATION = `
  SELECT c.*, l.nom AS livreur_nom, r.nom AS restaurant_nom
  FROM collaborations c
  JOIN livreurs l ON l.id = c.livreur_id
  LEFT JOIN restaurants_noms r ON r.restaurant_id = c.restaurant_id`;

const SELECT_COURSE = `
  SELECT c.*, l.nom AS livreur_nom, l.telephone AS livreur_telephone, r.nom AS restaurant_nom
  FROM courses c
  LEFT JOIN livreurs l ON l.id = c.livreur_id
  LEFT JOIN restaurants_noms r ON r.restaurant_id = c.restaurant_id`;

@Injectable()
export class Depot {
  constructor(readonly base: Base) {}

  // ---- Livreurs ----

  async lireLivreur(
    id: string,
    ex: Executeur = this.base.pool,
    verrou = false,
  ): Promise<Livreur | null> {
    const { rows } = await ex.query(
      `SELECT * FROM livreurs WHERE id = $1${verrou ? ' FOR UPDATE' : ''}`,
      [id],
    );
    return rows[0] ? livreurDepuis(rows[0]) : null;
  }

  async insererLivreur(
    c: pg.PoolClient,
    l: Omit<Livreur, 'creeLe' | 'disponible'> & { disponible?: boolean },
  ): Promise<Livreur> {
    const { rows } = await c.query(
      `INSERT INTO livreurs (id, nom, telephone, type, statut, disponible, moyen, piece_identite_url,
         restaurant_id, photo_url, zones, dossier)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12) RETURNING *`,
      [
        l.id,
        l.nom,
        l.telephone,
        l.type,
        l.statut,
        l.disponible ?? false,
        l.moyen ?? null,
        l.pieceIdentiteUrl ?? null,
        l.restaurantId ?? null,
        l.photoUrl ?? null,
        l.zones ?? [],
        l.dossier ?? {},
      ],
    );
    return livreurDepuis(rows[0]);
  }

  /** Modifie le profil du livreur : seuls les champs fournis changent ; `null` efface. */
  async modifierProfilLivreur(
    id: string,
    champs: {
      nom?: string;
      moyen?: string | null;
      pieceIdentiteUrl?: string | null;
      photoUrl?: string | null;
      zones?: string[];
      dossier?: DossierLivreur;
    },
  ): Promise<Livreur | null> {
    const colonnes: [string, unknown][] = [];
    const champ = (col: string, v: unknown) => v !== undefined && colonnes.push([col, v]);
    champ('nom', champs.nom);
    champ('moyen', champs.moyen);
    champ('piece_identite_url', champs.pieceIdentiteUrl);
    champ('photo_url', champs.photoUrl);
    champ('zones', champs.zones);
    if (!colonnes.length && !champs.dossier) return this.lireLivreur(id);
    const sets = colonnes.map(([col], i) => `${col} = $${i + 2}`);
    const valeurs = [id, ...colonnes.map(([, v]) => v)];
    if (champs.dossier) {
      // Fusion : les clés fournies remplacent, les clés à null sont retirées.
      valeurs.push(JSON.stringify(champs.dossier));
      sets.push(`dossier = jsonb_strip_nulls(dossier || $${valeurs.length}::jsonb)`);
    }
    const { rows } = await this.base.pool.query(
      `UPDATE livreurs SET ${sets.join(', ')}, modifie_le = now() WHERE id = $1 RETURNING *`,
      valeurs,
    );
    return rows[0] ? livreurDepuis(rows[0]) : null;
  }

  async changerStatutLivreur(c: pg.PoolClient, id: string, statut: StatutLivreur, motif?: string) {
    await c.query(
      `UPDATE livreurs SET statut = $2, motif = $3,
         disponible = CASE WHEN $2 = 'valide' THEN disponible ELSE false END, modifie_le = now()
       WHERE id = $1`,
      [id, statut, motif ?? null],
    );
  }

  async changerDisponibilite(id: string, disponible: boolean) {
    await this.base.pool.query(
      'UPDATE livreurs SET disponible = $2, modifie_le = now() WHERE id = $1',
      [id, disponible],
    );
  }

  async listerLivreursAdmin(statut?: StatutLivreur): Promise<Livreur[]> {
    const { rows } = await this.base.pool.query(
      `SELECT * FROM livreurs WHERE type = 'independant' AND ($1::text IS NULL OR statut = $1)
       ORDER BY cree_le, id`,
      [statut ?? null],
    );
    return rows.map(livreurDepuis);
  }

  /** Livreurs rattachés au restaurant : les siens, et les indépendants à collaboration `acceptee`. */
  async livreursDuRestaurant(
    restaurantId: string,
    ex: Executeur = this.base.pool,
  ): Promise<Livreur[]> {
    const { rows } = await ex.query(
      `SELECT l.* FROM livreurs l WHERE l.restaurant_id = $1
       UNION
       SELECT l.* FROM livreurs l JOIN collaborations c ON c.livreur_id = l.id
       WHERE c.restaurant_id = $1 AND c.statut = 'acceptee'
       ORDER BY nom, id`,
      [restaurantId],
    );
    return rows.map(livreurDepuis);
  }

  async estRattache(livreurId: string, restaurantId: string, ex: Executeur = this.base.pool) {
    const { rowCount } = await ex.query(
      `SELECT 1 FROM livreurs WHERE id = $1 AND restaurant_id = $2
       UNION ALL
       SELECT 1 FROM collaborations WHERE livreur_id = $1 AND restaurant_id = $2 AND statut = 'acceptee'`,
      [livreurId, restaurantId],
    );
    return (rowCount ?? 0) > 0;
  }

  /** Restaurants pour lesquels le livreur livre (le sien, ou ses collaborations acceptées). */
  async restaurantsDuLivreur(livreur: Livreur) {
    const { rows } = await this.base.pool.query<{ restaurant_id: string; nom: string | null }>(
      `SELECT x.restaurant_id, r.nom FROM (
         SELECT restaurant_id FROM livreurs WHERE id = $1 AND restaurant_id IS NOT NULL
         UNION
         SELECT restaurant_id FROM collaborations WHERE livreur_id = $1 AND statut = 'acceptee'
       ) x LEFT JOIN restaurants_noms r ON r.restaurant_id = x.restaurant_id
       ORDER BY r.nom NULLS LAST, x.restaurant_id`,
      [livreur.id],
    );
    return rows.map((r) => ({
      restaurantId: r.restaurant_id,
      ...(r.nom ? { restaurantNom: r.nom } : {}),
    }));
  }

  async memoriserNomRestaurant(restaurantId: string, nom: string) {
    await this.base.pool.query(
      `INSERT INTO restaurants_noms (restaurant_id, nom) VALUES ($1, $2)
       ON CONFLICT (restaurant_id) DO UPDATE SET nom = EXCLUDED.nom, lu_le = now()`,
      [restaurantId, nom],
    );
  }

  async nomRestaurantConnu(restaurantId: string): Promise<boolean> {
    const { rowCount } = await this.base.pool.query(
      'SELECT 1 FROM restaurants_noms WHERE restaurant_id = $1',
      [restaurantId],
    );
    return (rowCount ?? 0) > 0;
  }

  // ---- Collaborations ----

  async lireCollaboration(id: string, ex: Executeur = this.base.pool, verrou = false) {
    const { rows } = await ex.query(
      `${SELECT_COLLABORATION} WHERE c.id = $1${verrou ? ' FOR UPDATE OF c' : ''}`,
      [id],
    );
    return rows[0] ? collaborationDepuis(rows[0]) : null;
  }

  /** Insère une demande ; `null` si une demande ou collaboration active existe déjà (index unique). */
  async insererCollaboration(
    c: pg.PoolClient,
    d: { id: string; livreurId: string; restaurantId: string; message?: string },
  ): Promise<boolean> {
    const { rowCount } = await c.query(
      `INSERT INTO collaborations (id, livreur_id, restaurant_id, statut, message)
       VALUES ($1, $2, $3, 'demandee', $4) ON CONFLICT DO NOTHING`,
      [d.id, d.livreurId, d.restaurantId, d.message ?? null],
    );
    return (rowCount ?? 0) > 0;
  }

  async changerStatutCollaboration(
    c: pg.PoolClient,
    id: string,
    statut: StatutCollaboration,
    motif?: string,
  ) {
    await c.query(
      'UPDATE collaborations SET statut = $2, motif = $3, modifie_le = now() WHERE id = $1',
      [id, statut, motif ?? null],
    );
  }

  async collaborationsDuLivreur(livreurId: string) {
    const { rows } = await this.base.pool.query(
      `${SELECT_COLLABORATION} WHERE c.livreur_id = $1 ORDER BY c.cree_le DESC, c.id`,
      [livreurId],
    );
    return rows.map(collaborationDepuis);
  }

  async collaborationsDuRestaurant(restaurantId: string, statut?: StatutCollaboration) {
    const { rows } = await this.base.pool.query(
      `${SELECT_COLLABORATION} WHERE c.restaurant_id = $1 AND ($2::text IS NULL OR c.statut = $2)
       ORDER BY c.cree_le DESC, c.id`,
      [restaurantId, statut ?? null],
    );
    return rows.map(collaborationDepuis);
  }

  // ---- Courses ----

  async lireCourse(id: string, ex: Executeur = this.base.pool, verrou = false) {
    const { rows } = await ex.query(
      `${SELECT_COURSE} WHERE c.id = $1${verrou ? ' FOR UPDATE OF c' : ''}`,
      [id],
    );
    return rows[0] ? courseDepuis(rows[0]) : null;
  }

  async lireCourseParCommande(commandeId: string, ex: Executeur = this.base.pool, verrou = false) {
    const { rows } = await ex.query(
      `${SELECT_COURSE} WHERE c.commande_id = $1${verrou ? ' FOR UPDATE OF c' : ''}`,
      [commandeId],
    );
    return rows[0] ? courseDepuis(rows[0]) : null;
  }

  /** Insère la course de la commande ; `false` si elle existe déjà. */
  async insererCourse(
    c: pg.PoolClient,
    d: Pick<
      Course,
      | 'id'
      | 'commandeId'
      | 'restaurantId'
      | 'clientId'
      | 'modePaiement'
      | 'fraisLivraison'
      | 'aEncaisser'
      | 'codeChiffre'
    > & { livraison?: AdresseLivraison },
  ): Promise<boolean> {
    const { rowCount } = await c.query(
      `INSERT INTO courses (id, commande_id, restaurant_id, client_id, statut, mode_paiement,
         frais_livraison, a_encaisser, livraison, code_chiffre)
       VALUES ($1, $2, $3, $4, 'a_attribuer', $5, $6, $7, $8, $9) ON CONFLICT (commande_id) DO NOTHING`,
      [
        d.id,
        d.commandeId,
        d.restaurantId,
        d.clientId,
        d.modePaiement,
        d.fraisLivraison,
        d.aEncaisser,
        d.livraison ? JSON.stringify(d.livraison) : null,
        d.codeChiffre,
      ],
    );
    return (rowCount ?? 0) > 0;
  }

  async changerStatutCourse(
    c: pg.PoolClient,
    id: string,
    statut: StatutCourse,
    champs: { livreurId?: string | null; especesEncaissees?: number } = {},
  ) {
    await c.query(
      `UPDATE courses SET statut = $2,
         livreur_id = CASE WHEN $3::boolean THEN $4::uuid ELSE livreur_id END,
         especes_encaissees = COALESCE($5, especes_encaissees),
         livree_le = CASE WHEN $2 = 'livree' THEN now() ELSE livree_le END,
         non_remise_le = CASE WHEN $2 = 'non_remise' THEN now() ELSE non_remise_le END,
         livreur_lat = CASE WHEN $2 = 'recuperee' THEN livreur_lat END,
         livreur_lng = CASE WHEN $2 = 'recuperee' THEN livreur_lng END,
         livreur_position_le = CASE WHEN $2 = 'recuperee' THEN livreur_position_le END,
         modifie_le = now()
       WHERE id = $1`,
      [
        id,
        statut,
        'livreurId' in champs,
        champs.livreurId ?? null,
        champs.especesEncaissees ?? null,
      ],
    );
  }

  async majInfosLivraison(id: string, infos: { livraison: AdresseLivraison; aEncaisser: number }) {
    await this.base.pool.query(
      `UPDATE courses SET livraison = $2, a_encaisser = $3, modifie_le = now()
       WHERE id = $1 AND statut NOT IN ('livree', 'annulee', 'non_remise')`,
      [id, JSON.stringify(infos.livraison), infos.aEncaisser],
    );
  }

  /** Remplace la position du livreur ; `false` si la course n'est plus à lui ou plus en cours. */
  async majPositionLivreur(id: string, livreurId: string, p: { lat: number; lng: number }) {
    const { rowCount } = await this.base.pool.query(
      `UPDATE courses SET livreur_lat = $3, livreur_lng = $4, livreur_position_le = now()
       WHERE id = $1 AND livreur_id = $2 AND statut IN ('acceptee', 'recuperee')`,
      [id, livreurId, p.lat, p.lng],
    );
    return (rowCount ?? 0) > 0;
  }

  async compterEssaiCode(c: pg.PoolClient, id: string) {
    await c.query('UPDATE courses SET essais_code = essais_code + 1 WHERE id = $1', [id]);
  }

  async reinitialiserEssais(c: pg.PoolClient, id: string) {
    await c.query('UPDATE courses SET essais_code = 0, modifie_le = now() WHERE id = $1', [id]);
  }

  async historiser(
    c: pg.PoolClient,
    courseId: string,
    ancien: StatutCourse | null,
    nouveau: StatutCourse,
    livreurId: string | undefined,
    parUtilisateurId: string | undefined,
    note?: string,
  ) {
    await c.query(
      `INSERT INTO historique_courses (course_id, ancien, nouveau, livreur_id, par_utilisateur_id, note)
       VALUES ($1, $2, $3, $4, $5, $6)`,
      [courseId, ancien, nouveau, livreurId ?? null, parUtilisateurId ?? null, note ?? null],
    );
  }

  async historique(courseId: string): Promise<{ statut: StatutCourse; le: string }[]> {
    const { rows } = await this.base.pool.query<{ nouveau: StatutCourse; le: Date }>(
      'SELECT nouveau, le FROM historique_courses WHERE course_id = $1 ORDER BY id',
      [courseId],
    );
    return rows.map((r) => ({ statut: r.nouveau, le: r.le.toISOString() }));
  }

  async coursesDuLivreur(livreurId: string, filtres: { restaurantId?: string; enCours?: boolean }) {
    const { rows } = await this.base.pool.query(
      `${SELECT_COURSE} WHERE c.livreur_id = $1
         AND ($2::uuid IS NULL OR c.restaurant_id = $2)
         AND ($3::boolean IS NULL OR (c.statut IN ('proposee', 'acceptee', 'recuperee')) = $3)
       ORDER BY (c.statut IN ('proposee', 'acceptee', 'recuperee')) DESC, c.cree_le DESC, c.id
       LIMIT 200`,
      [livreurId, filtres.restaurantId ?? null, filtres.enCours ?? null],
    );
    return rows.map(courseDepuis);
  }

  /** Courses proposées à ce livreur pour ce restaurant (à remettre `a_attribuer` à la fin d'une collaboration). */
  async coursesProposees(c: pg.PoolClient, livreurId: string, restaurantId: string) {
    const { rows } = await c.query(
      `${SELECT_COURSE} WHERE c.livreur_id = $1 AND c.restaurant_id = $2 AND c.statut = 'proposee'
       FOR UPDATE OF c`,
      [livreurId, restaurantId],
    );
    return rows.map(courseDepuis);
  }

  /** Gain compté : course livrée ou non remise, sauf si l'admin l'a retiré. */
  async gains(livreurId: string, debut: Date, fin: Date) {
    const { rows } = await this.base.pool.query<{
      restaurant_id: string;
      restaurant_nom: string | null;
      courses: string;
      gains: string;
      especes: string;
    }>(
      `SELECT c.restaurant_id, r.nom AS restaurant_nom, count(*) AS courses,
              sum(c.frais_livraison) FILTER (WHERE NOT c.gain_retire) AS gains,
              sum(COALESCE(c.especes_encaissees, 0)) AS especes
       FROM courses c LEFT JOIN restaurants_noms r ON r.restaurant_id = c.restaurant_id
       WHERE c.livreur_id = $1 AND c.statut IN ('livree', 'non_remise')
         AND COALESCE(c.livree_le, c.non_remise_le) >= $2
         AND COALESCE(c.livree_le, c.non_remise_le) < $3
       GROUP BY c.restaurant_id, r.nom ORDER BY gains DESC NULLS LAST, c.restaurant_id`,
      [livreurId, debut, fin],
    );
    return rows.map((r) => ({
      restaurantId: r.restaurant_id,
      ...(r.restaurant_nom ? { restaurantNom: r.restaurant_nom } : {}),
      courses: Number(r.courses),
      gains: Number(r.gains),
      especes: Number(r.especes),
    }));
  }

  /** Ce que le restaurant doit à chaque livreur sur la période, même s'il ne livre plus pour lui. */
  async gainsDuRestaurant(restaurantId: string, debut: Date, fin: Date) {
    const { rows } = await this.base.pool.query<Record<string, string>>(
      `SELECT c.livreur_id, l.nom, l.telephone, count(*) AS courses,
              count(*) FILTER (WHERE c.statut = 'non_remise') AS non_remises,
              sum(c.frais_livraison) FILTER (WHERE NOT c.gain_retire) AS gains,
              sum(COALESCE(c.especes_encaissees, 0)) AS especes
       FROM courses c JOIN livreurs l ON l.id = c.livreur_id
       WHERE c.restaurant_id = $1 AND c.statut IN ('livree', 'non_remise')
         AND COALESCE(c.livree_le, c.non_remise_le) >= $2
         AND COALESCE(c.livree_le, c.non_remise_le) < $3
       GROUP BY c.livreur_id, l.nom, l.telephone ORDER BY l.nom, c.livreur_id`,
      [restaurantId, debut, fin],
    );
    return rows.map((r) => ({
      livreurId: r.livreur_id!,
      livreurNom: r.nom!,
      ...(r.telephone ? { livreurTelephone: r.telephone } : {}),
      courses: Number(r.courses),
      nonRemises: Number(r.non_remises),
      gains: Number(r.gains),
      especesEncaissees: Number(r.especes),
    }));
  }

  // ---- Événements reçus ----

  /**
   * Compte supprimé. Client : ses courses gardent le quartier, sans adresse, téléphone ni position.
   * Livreur : identité, photo, papiers, zones et positions effacés, rattachements terminés ; ses
   * courses et ses gains restent, sans nom.
   */
  async anonymiserUtilisateur(c: pg.PoolClient, id: string): Promise<void> {
    await c.query(
      `UPDATE courses
       SET livraison = jsonb_build_object('quartier', livraison->'quartier', 'adresse', '', 'telephone', ''),
           modifie_le = now()
       WHERE client_id = $1 AND livraison IS NOT NULL`,
      [id],
    );
    await c.query(
      `UPDATE courses SET livreur_lat = NULL, livreur_lng = NULL, livreur_position_le = NULL
       WHERE client_id = $1 OR livreur_id = $1`,
      [id],
    );
    await c.query(
      `UPDATE collaborations
       SET statut = CASE WHEN statut IN ('demandee', 'acceptee') THEN 'terminee' ELSE statut END,
           message = NULL, modifie_le = now()
       WHERE livreur_id = $1`,
      [id],
    );
    await c.query(
      `UPDATE livreurs
       SET nom = 'Compte supprimé', telephone = '', statut = 'suspendu', disponible = false,
           moyen = NULL, piece_identite_url = NULL, photo_url = NULL, zones = '{}', dossier = '{}',
           motif = NULL, modifie_le = now()
       WHERE id = $1`,
      [id],
    );
  }

  /** Marque un événement reçu comme traité ; `false` s'il l'était déjà (règle 6). */
  async marquerTraite(c: pg.PoolClient, id: string, sujet: string): Promise<boolean> {
    const { rowCount } = await c.query(
      'INSERT INTO evenements_traites (id, sujet) VALUES ($1, $2) ON CONFLICT DO NOTHING',
      [id, sujet],
    );
    return (rowCount ?? 0) > 0;
  }
}
