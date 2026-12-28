import { Injectable } from '@nestjs/common';
import type { Acces, DocEvenementTraite } from '@resto/base-mongo';
import type { Langue, Role } from '@resto/contracts';
import { randomUUID } from 'node:crypto';
import { Base } from '../db/base.js';
import type {
  DocAnnonce,
  DocAppareil,
  DocNotification,
  DocProprietaire,
  DocRappel,
  DocReservation,
  DocUtilisateur,
} from '../db/collections.js';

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

const appareils = (a: Acces) => a.col<DocAppareil>('appareils');
const notifications = (a: Acces) => a.col<DocNotification>('notifications');
const utilisateurs = (a: Acces) => a.col<DocUtilisateur>('utilisateurs');
const proprietaires = (a: Acces) => a.col<DocProprietaire>('proprietaires');
const reservations = (a: Acces) => a.col<DocReservation>('reservations');
const rappels = (a: Acces) => a.col<DocRappel>('rappels');

const nouvelle = (
  n: Omit<NotificationEnregistree, 'id'> & { origine: string },
): DocNotification => ({
  _id: randomUUID(),
  utilisateur_id: n.utilisateurId,
  type: n.type,
  titre: n.titre,
  texte: n.texte,
  lien: n.lien ?? null,
  lue: false,
  origine: n.origine,
  cree_le: new Date(),
});

const versEnregistree = (d: DocNotification): NotificationEnregistree => ({
  id: d._id,
  utilisateurId: d.utilisateur_id,
  type: d.type,
  titre: d.titre,
  texte: d.texte,
  ...(d.lien ? { lien: d.lien } : {}),
});

@Injectable()
export class DepotNotifications {
  constructor(readonly base: Base) {}

  /** Vrai si cet `id` d'enveloppe a déjà été traité. */
  async dejaTraite(id: string): Promise<boolean> {
    const vu = await this.base.acces.col<DocEvenementTraite>('evenements_traites').un({ _id: id });
    return vu !== null;
  }

  // ---- Boîte de notifications ----

  /** Enregistre une notification ; rien si le même destinataire l'a déjà pour cette origine. */
  async inserer(
    c: Acces,
    n: Omit<NotificationEnregistree, 'id'> & { origine: string },
  ): Promise<NotificationEnregistree | null> {
    const doc = nouvelle(n);
    const inseree = await notifications(c).insererSiAbsent(doc, {
      origine: doc.origine,
      utilisateur_id: doc.utilisateur_id,
    });
    return inseree ? versEnregistree(doc) : null;
  }

  /** Une notification par utilisateur connu de la cible, dans sa langue (fr par défaut). */
  async diffuserAnnonce(c: Acces, annonceId: string): Promise<NotificationEnregistree[]> {
    const annonce = await c.col<DocAnnonce>('annonces').un({ _id: annonceId });
    if (!annonce) return [];
    const origine = `annonce:${annonceId}`;
    const deja = new Set(
      (await notifications(c).trouver({ origine })).map((n) => n.utilisateur_id),
    );
    const cibles = await utilisateurs(c).trouver(
      annonce.cible === 'tous' ? {} : { roles: annonce.cible },
    );
    const docs = cibles
      .filter((u) => !deja.has(u._id))
      .map((u) =>
        nouvelle({
          utilisateurId: u._id,
          type: 'annonce',
          titre: u.langue === 'en' ? annonce.titre_en : annonce.titre_fr,
          texte: u.langue === 'en' ? annonce.texte_en : annonce.texte_fr,
          lien: '/notifications',
          origine,
        }),
      );
    await notifications(c).insererTous(docs);
    return docs.map(versEnregistree);
  }

  async lister(
    utilisateurId: string,
    page: number,
    taillePage: number,
  ): Promise<{ elements: NotificationApi[]; total: number; nonLues: number }> {
    const siennes = { utilisateur_id: utilisateurId };
    const boite = notifications(this.base.acces);
    const [docs, total, nonLues] = await Promise.all([
      boite.trouver(siennes, {
        sort: { cree_le: -1, _id: -1 },
        skip: (page - 1) * taillePage,
        limit: taillePage,
      }),
      boite.compter(siennes),
      boite.compter({ ...siennes, lue: false }),
    ]);
    return {
      elements: docs.map((d) => ({
        id: d._id,
        type: d.type,
        titre: d.titre,
        texte: d.texte,
        ...(d.lien ? { lien: d.lien } : {}),
        lue: d.lue,
        creeLe: d.cree_le.toISOString(),
      })),
      total,
      nonLues,
    };
  }

  /** Marque lues les notifications de l'utilisateur (toutes si `ids` est absent). */
  async marquerLues(utilisateurId: string, ids?: string[]): Promise<void> {
    await notifications(this.base.acces).modifierTous(
      { utilisateur_id: utilisateurId, lue: false, ...(ids ? { _id: { $in: ids } } : {}) },
      { $set: { lue: true } },
    );
  }

  // ---- Appareils ----

  /** Idempotent par jeton ; un jeton réenregistré par un autre utilisateur change de propriétaire. */
  async enregistrerAppareil(utilisateurId: string, jeton: string, plateforme: string) {
    const maintenant = new Date();
    await appareils(this.base.acces).modifier(
      { _id: jeton },
      {
        $set: { utilisateur_id: utilisateurId, plateforme, maj_le: maintenant },
        $setOnInsert: { cree_le: maintenant },
      },
      { upsert: true },
    );
  }

  /** Ne retire que le jeton de l'utilisateur lui-même. */
  async oublierAppareil(utilisateurId: string, jeton: string) {
    await appareils(this.base.acces).effacer({ _id: jeton, utilisateur_id: utilisateurId });
  }

  async supprimerJeton(jeton: string) {
    await appareils(this.base.acces).effacer({ _id: jeton });
  }

  async appareilsDe(utilisateurIds: string[]): Promise<{ jeton: string; utilisateurId: string }[]> {
    if (utilisateurIds.length === 0) return [];
    const docs = await appareils(this.base.acces).trouver({
      utilisateur_id: { $in: utilisateurIds },
    });
    return docs.map((d) => ({ jeton: d._id, utilisateurId: d.utilisateur_id }));
  }

  // ---- Utilisateurs connus (langue de secours, rôles pour les annonces) ----

  /** Ajoute des rôles (sans en retirer) et, si fournie, retient la langue. */
  async noterUtilisateur(
    c: Acces,
    id: string,
    roles: readonly Role[],
    langue?: Langue,
  ): Promise<void> {
    // L'app relit la boîte toutes les 20 s : pas d'écriture quand rien ne change.
    const connu = await utilisateurs(c).un({ _id: id });
    if (
      connu &&
      roles.every((r) => connu.roles.includes(r)) &&
      (!langue || connu.langue === langue)
    ) {
      return;
    }
    await utilisateurs(c).modifier(
      { _id: id },
      {
        $addToSet: { roles: { $each: [...roles] } },
        $set: { maj_le: new Date(), ...(langue ? { langue } : {}) },
        ...(langue ? {} : { $setOnInsert: { langue: null } }),
      },
      { upsert: true },
    );
  }

  /** Remplace les rôles connus par la liste complète publiée par Comptes. */
  async remplacerRoles(c: Acces, id: string, roles: readonly Role[]): Promise<void> {
    await utilisateurs(c).modifier(
      { _id: id },
      {
        $set: { roles: [...new Set(roles)].sort(), maj_le: new Date() },
        $setOnInsert: { langue: null },
      },
      { upsert: true },
    );
  }

  async admins(): Promise<string[]> {
    return (await utilisateurs(this.base.acces).trouver({ roles: 'admin' })).map((u) => u._id);
  }

  async langueConnue(id: string): Promise<Langue | null> {
    return (await utilisateurs(this.base.acces).un({ _id: id }))?.langue ?? null;
  }

  // ---- Cache des propriétaires de restaurant ----

  async proprietaire(
    restaurantId: string,
  ): Promise<{ proprietaireId: string; nom?: string } | null> {
    const d = await proprietaires(this.base.acces).un({ _id: restaurantId });
    return d ? { proprietaireId: d.proprietaire_id, ...(d.nom ? { nom: d.nom } : {}) } : null;
  }

  async retenirProprietaire(c: Acces, restaurantId: string, proprietaireId: string, nom?: string) {
    await proprietaires(c).modifier(
      { _id: restaurantId },
      {
        $set: { proprietaire_id: proprietaireId, maj_le: new Date(), ...(nom ? { nom } : {}) },
        ...(nom ? {} : { $setOnInsert: { nom: null } }),
      },
      { upsert: true },
    );
  }

  async oublierProprietaire(c: Acces, restaurantId: string) {
    await proprietaires(c).effacer({ _id: restaurantId });
  }

  // ---- Réservations et rappels ----

  async retenirReservation(
    c: Acces,
    r: {
      id: string;
      restaurantId: string;
      clientId: string;
      date: string;
      heure: string;
      personnes: number;
    },
  ) {
    await reservations(c).insererSiAbsent({
      _id: r.id,
      restaurant_id: r.restaurantId,
      client_id: r.clientId,
      date: r.date,
      heure: r.heure,
      personnes: r.personnes,
    });
  }

  async reservation(id: string): Promise<{
    restaurantId: string;
    clientId: string;
    date: string;
    heure: string;
    personnes: number;
  } | null> {
    const d = await reservations(this.base.acces).un({ _id: id });
    return d
      ? {
          restaurantId: d.restaurant_id,
          clientId: d.client_id,
          date: d.date,
          heure: d.heure,
          personnes: d.personnes,
        }
      : null;
  }

  /** Compte supprimé : appareils, boîte, rôles, langue et rappels effacés. */
  async effacerUtilisateur(c: Acces, id: string): Promise<void> {
    await appareils(c).effacerTous({ utilisateur_id: id });
    await notifications(c).effacerTous({ utilisateur_id: id });
    await utilisateurs(c).effacer({ _id: id });
    await proprietaires(c).effacerTous({ proprietaire_id: id });
    const siennes = await reservations(c).trouver({ client_id: id }, { projection: { _id: 1 } });
    await rappels(c).effacerTous({ _id: { $in: siennes.map((r) => r._id) } });
  }

  async programmerRappel(c: Acces, reservationId: string, creneau: Date, envoyerLe: Date) {
    await rappels(c).insererSiAbsent({
      _id: reservationId,
      creneau_le: creneau,
      envoyer_le: envoyerLe,
      envoye_le: null,
    });
  }

  /** Supprime le rappel pas encore envoyé ; renvoie `true` s'il y en avait un. */
  async annulerRappel(c: Acces, reservationId: string): Promise<boolean> {
    return (await rappels(c).effacer({ _id: reservationId, envoye_le: null })) === 1;
  }

  async rappelsDus(maintenant: Date, lot = 100): Promise<string[]> {
    const docs = await rappels(this.base.acces).trouver(
      { envoye_le: null, envoyer_le: { $lte: maintenant } },
      { sort: { envoyer_le: 1 }, limit: lot },
    );
    return docs.map((d) => d._id);
  }

  /** Marque le rappel envoyé et le renvoie ; `null` s'il a été envoyé ou annulé entre-temps. */
  async prendreRappel(c: Acces, reservationId: string): Promise<{ creneauLe: Date } | null> {
    const d = await rappels(c).modifierEtLire(
      { _id: reservationId, envoye_le: null },
      { $set: { envoye_le: new Date() } },
    );
    return d ? { creneauLe: d.creneau_le } : null;
  }
}
