import { Injectable } from '@nestjs/common';
import type { Langue, Role } from '@resto/contracts';
import type pg from 'pg';
import { Base } from '../db/base.js';

/** Une notification telle qu'enregistrée, prête à être poussée. */
export interface NotificationEnregistree {
  id: string;
  utilisateurId: string;
  type: string;
  titre: string;
  texte: string;
  lien?: string;
}

/** Objet `Notification` de l'OpenAPI. */
export interface NotificationApi {
  id: string;
  type: string;
  titre: string;
  texte: string;
  lien?: string;
  lue: boolean;
  creeLe: string;
}

type Executant = pg.PoolClient | pg.Pool;

interface LigneNotification {
  id: string;
  utilisateur_id: string;
  type: string;
  titre: string;
  texte: string;
  lien: string | null;
  lue: boolean;
  cree_le: Date;
}

const versEnregistree = (l: LigneNotification): NotificationEnregistree => ({
  id: l.id,
  utilisateurId: l.utilisateur_id,
  type: l.type,
  titre: l.titre,
  texte: l.texte,
  ...(l.lien ? { lien: l.lien } : {}),
});

@Injectable()
export class DepotNotifications {
  constructor(readonly base: Base) {}

  // ---- Idempotence des événements reçus ----

  /** `false` si cet `id` d'enveloppe a déjà été traité. */
  async marquerTraite(c: pg.PoolClient, id: string, sujet: string): Promise<boolean> {
    const r = await c.query(
      'INSERT INTO evenements_traites (id, sujet) VALUES ($1, $2) ON CONFLICT DO NOTHING',
      [id, sujet],
    );
    return r.rowCount === 1;
  }

  async dejaTraite(id: string): Promise<boolean> {
    const r = await this.base.pool.query('SELECT 1 FROM evenements_traites WHERE id = $1', [id]);
    return (r.rowCount ?? 0) > 0;
  }

  // ---- Boîte de notifications ----

  /** Enregistre une notification ; rien si le même destinataire l'a déjà pour cette origine. */
  async inserer(
    c: pg.PoolClient,
    n: Omit<NotificationEnregistree, 'id'> & { origine: string },
  ): Promise<NotificationEnregistree | null> {
    const { rows } = await c.query<LigneNotification>(
      `INSERT INTO notifications (id, utilisateur_id, type, titre, texte, lien, origine)
       VALUES (gen_random_uuid(), $1, $2, $3, $4, $5, $6)
       ON CONFLICT (origine, utilisateur_id) DO NOTHING
       RETURNING *`,
      [n.utilisateurId, n.type, n.titre, n.texte, n.lien ?? null, n.origine],
    );
    return rows[0] ? versEnregistree(rows[0]) : null;
  }

  /** Une notification par utilisateur connu de la cible, dans sa langue (fr par défaut). */
  async diffuserAnnonce(c: pg.PoolClient, annonceId: string): Promise<NotificationEnregistree[]> {
    const { rows } = await c.query<LigneNotification>(
      `INSERT INTO notifications (id, utilisateur_id, type, titre, texte, lien, origine)
       SELECT gen_random_uuid(), u.id, 'annonce',
              CASE WHEN u.langue = 'en' THEN a.titre_en ELSE a.titre_fr END,
              CASE WHEN u.langue = 'en' THEN a.texte_en ELSE a.texte_fr END,
              '/notifications', 'annonce:' || a.id
         FROM annonces a JOIN utilisateurs u ON a.cible = 'tous' OR a.cible = ANY (u.roles)
        WHERE a.id = $1
       ON CONFLICT (origine, utilisateur_id) DO NOTHING
       RETURNING *`,
      [annonceId],
    );
    return rows.map(versEnregistree);
  }

  async lister(
    utilisateurId: string,
    page: number,
    taillePage: number,
  ): Promise<{ elements: NotificationApi[]; total: number; nonLues: number }> {
    const [liste, compte] = await Promise.all([
      this.base.pool.query<LigneNotification>(
        `SELECT * FROM notifications WHERE utilisateur_id = $1
         ORDER BY cree_le DESC, id DESC LIMIT $2 OFFSET $3`,
        [utilisateurId, taillePage, (page - 1) * taillePage],
      ),
      this.base.pool.query<{ total: number; non_lues: number }>(
        `SELECT count(*)::int AS total, count(*) FILTER (WHERE NOT lue)::int AS non_lues
         FROM notifications WHERE utilisateur_id = $1`,
        [utilisateurId],
      ),
    ]);
    return {
      elements: liste.rows.map((l) => ({
        id: l.id,
        type: l.type,
        titre: l.titre,
        texte: l.texte,
        ...(l.lien ? { lien: l.lien } : {}),
        lue: l.lue,
        creeLe: l.cree_le.toISOString(),
      })),
      total: compte.rows[0]!.total,
      nonLues: compte.rows[0]!.non_lues,
    };
  }

  /** Marque lues les notifications de l'utilisateur (toutes si `ids` est absent). */
  async marquerLues(utilisateurId: string, ids?: string[]): Promise<void> {
    if (ids) {
      await this.base.pool.query(
        'UPDATE notifications SET lue = true WHERE utilisateur_id = $1 AND id = ANY ($2::uuid[]) AND NOT lue',
        [utilisateurId, ids],
      );
    } else {
      await this.base.pool.query(
        'UPDATE notifications SET lue = true WHERE utilisateur_id = $1 AND NOT lue',
        [utilisateurId],
      );
    }
  }

  // ---- Appareils ----

  /** Idempotent par jeton ; un jeton réenregistré par un autre utilisateur change de propriétaire. */
  async enregistrerAppareil(utilisateurId: string, jeton: string, plateforme: string) {
    await this.base.pool.query(
      `INSERT INTO appareils (jeton_fcm, utilisateur_id, plateforme) VALUES ($1, $2, $3)
       ON CONFLICT (jeton_fcm) DO UPDATE
         SET utilisateur_id = EXCLUDED.utilisateur_id, plateforme = EXCLUDED.plateforme, maj_le = now()`,
      [jeton, utilisateurId, plateforme],
    );
  }

  /** Ne retire que le jeton de l'utilisateur lui-même. */
  async oublierAppareil(utilisateurId: string, jeton: string) {
    await this.base.pool.query(
      'DELETE FROM appareils WHERE jeton_fcm = $1 AND utilisateur_id = $2',
      [jeton, utilisateurId],
    );
  }

  async supprimerJeton(jeton: string) {
    await this.base.pool.query('DELETE FROM appareils WHERE jeton_fcm = $1', [jeton]);
  }

  async appareilsDe(utilisateurIds: string[]): Promise<{ jeton: string; utilisateurId: string }[]> {
    if (utilisateurIds.length === 0) return [];
    const { rows } = await this.base.pool.query<{ jeton_fcm: string; utilisateur_id: string }>(
      'SELECT jeton_fcm, utilisateur_id FROM appareils WHERE utilisateur_id = ANY ($1::uuid[])',
      [utilisateurIds],
    );
    return rows.map((r) => ({ jeton: r.jeton_fcm, utilisateurId: r.utilisateur_id }));
  }

  // ---- Utilisateurs connus (langue de secours, rôles pour les annonces) ----

  /** Ajoute des rôles (sans en retirer) et, si fournie, retient la langue. */
  async noterUtilisateur(
    c: Executant,
    id: string,
    roles: readonly Role[],
    langue?: Langue,
  ): Promise<void> {
    await c.query(
      `INSERT INTO utilisateurs (id, roles, langue) VALUES ($1, $2::text[], $3)
       ON CONFLICT (id) DO UPDATE SET
         roles = ARRAY(SELECT DISTINCT unnest(utilisateurs.roles || EXCLUDED.roles) ORDER BY 1),
         langue = COALESCE(EXCLUDED.langue, utilisateurs.langue),
         maj_le = now()
       -- L'app relit la boîte toutes les 20 s : pas d'écriture quand rien ne change.
       WHERE NOT utilisateurs.roles @> EXCLUDED.roles
          OR (EXCLUDED.langue IS NOT NULL AND EXCLUDED.langue IS DISTINCT FROM utilisateurs.langue)`,
      [id, [...roles].sort(), langue ?? null],
    );
  }

  /** Remplace les rôles connus par la liste complète publiée par Comptes. */
  async remplacerRoles(c: Executant, id: string, roles: readonly Role[]): Promise<void> {
    await c.query(
      `INSERT INTO utilisateurs (id, roles) VALUES ($1, $2::text[])
       ON CONFLICT (id) DO UPDATE SET roles = EXCLUDED.roles, maj_le = now()`,
      [id, [...new Set(roles)].sort()],
    );
  }

  async admins(): Promise<string[]> {
    const { rows } = await this.base.pool.query<{ id: string }>(
      "SELECT id FROM utilisateurs WHERE roles @> ARRAY['admin']",
    );
    return rows.map((r) => r.id);
  }

  async langueConnue(id: string): Promise<Langue | null> {
    const { rows } = await this.base.pool.query<{ langue: Langue | null }>(
      'SELECT langue FROM utilisateurs WHERE id = $1',
      [id],
    );
    return rows[0]?.langue ?? null;
  }

  // ---- Cache des propriétaires de restaurant ----

  async proprietaire(
    restaurantId: string,
  ): Promise<{ proprietaireId: string; nom?: string } | null> {
    const { rows } = await this.base.pool.query<{ proprietaire_id: string; nom: string | null }>(
      'SELECT proprietaire_id, nom FROM proprietaires WHERE restaurant_id = $1',
      [restaurantId],
    );
    const r = rows[0];
    return r ? { proprietaireId: r.proprietaire_id, ...(r.nom ? { nom: r.nom } : {}) } : null;
  }

  async retenirProprietaire(
    c: Executant,
    restaurantId: string,
    proprietaireId: string,
    nom?: string,
  ) {
    await c.query(
      `INSERT INTO proprietaires (restaurant_id, proprietaire_id, nom) VALUES ($1, $2, $3)
       ON CONFLICT (restaurant_id) DO UPDATE
         SET proprietaire_id = EXCLUDED.proprietaire_id, nom = COALESCE(EXCLUDED.nom, proprietaires.nom), maj_le = now()`,
      [restaurantId, proprietaireId, nom ?? null],
    );
  }

  async oublierProprietaire(c: Executant, restaurantId: string) {
    await c.query('DELETE FROM proprietaires WHERE restaurant_id = $1', [restaurantId]);
  }

  // ---- Réservations et rappels ----

  async retenirReservation(
    c: pg.PoolClient,
    r: {
      id: string;
      restaurantId: string;
      clientId: string;
      date: string;
      heure: string;
      personnes: number;
    },
  ) {
    await c.query(
      `INSERT INTO reservations (id, restaurant_id, client_id, date, heure, personnes)
       VALUES ($1, $2, $3, $4, $5, $6) ON CONFLICT (id) DO NOTHING`,
      [r.id, r.restaurantId, r.clientId, r.date, r.heure, r.personnes],
    );
  }

  async reservation(id: string): Promise<{
    restaurantId: string;
    clientId: string;
    date: string;
    heure: string;
    personnes: number;
  } | null> {
    const { rows } = await this.base.pool.query<{
      restaurant_id: string;
      client_id: string;
      date: string;
      heure: string;
      personnes: number;
    }>('SELECT restaurant_id, client_id, date, heure, personnes FROM reservations WHERE id = $1', [
      id,
    ]);
    const r = rows[0];
    return r
      ? {
          restaurantId: r.restaurant_id,
          clientId: r.client_id,
          date: r.date,
          heure: r.heure,
          personnes: r.personnes,
        }
      : null;
  }

  /** Compte supprimé : appareils, boîte, rôles, langue, réservations et rappels effacés. */
  async effacerUtilisateur(c: Executant, id: string): Promise<void> {
    await c.query('DELETE FROM appareils WHERE utilisateur_id = $1', [id]);
    await c.query('DELETE FROM notifications WHERE utilisateur_id = $1', [id]);
    await c.query('DELETE FROM utilisateurs WHERE id = $1', [id]);
    await c.query('DELETE FROM proprietaires WHERE proprietaire_id = $1', [id]);
    await c.query(
      'DELETE FROM rappels WHERE reservation_id IN (SELECT id FROM reservations WHERE client_id = $1)',
      [id],
    );
  }

  async programmerRappel(c: pg.PoolClient, reservationId: string, creneau: Date, envoyerLe: Date) {
    await c.query(
      `INSERT INTO rappels (reservation_id, creneau_le, envoyer_le) VALUES ($1, $2, $3)
       ON CONFLICT (reservation_id) DO NOTHING`,
      [reservationId, creneau, envoyerLe],
    );
  }

  /** Supprime le rappel pas encore envoyé ; renvoie `true` s'il y en avait un. */
  async annulerRappel(c: pg.PoolClient, reservationId: string): Promise<boolean> {
    const r = await c.query('DELETE FROM rappels WHERE reservation_id = $1 AND envoye_le IS NULL', [
      reservationId,
    ]);
    return r.rowCount === 1;
  }

  async rappelsDus(maintenant: Date, lot = 100): Promise<string[]> {
    const { rows } = await this.base.pool.query<{ reservation_id: string }>(
      `SELECT reservation_id FROM rappels WHERE envoye_le IS NULL AND envoyer_le <= $1
       ORDER BY envoyer_le LIMIT $2`,
      [maintenant, lot],
    );
    return rows.map((r) => r.reservation_id);
  }

  /** Verrouille un rappel non envoyé ; `null` s'il a été envoyé ou annulé entre-temps. */
  async verrouillerRappel(
    c: pg.PoolClient,
    reservationId: string,
  ): Promise<{ creneauLe: Date } | null> {
    const { rows } = await c.query<{ creneau_le: Date }>(
      `SELECT creneau_le FROM rappels WHERE reservation_id = $1 AND envoye_le IS NULL
       FOR UPDATE SKIP LOCKED`,
      [reservationId],
    );
    return rows[0] ? { creneauLe: rows[0].creneau_le } : null;
  }

  async marquerRappelEnvoye(c: pg.PoolClient, reservationId: string) {
    await c.query('UPDATE rappels SET envoye_le = now() WHERE reservation_id = $1', [
      reservationId,
    ]);
  }
}
