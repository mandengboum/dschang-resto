import { Injectable } from '@nestjs/common';
import { enJson, type Acces, type Filter } from '@resto/base-mongo';
import type {
  IsoDateTime,
  StatutCourse,
  ModeCommande,
  ModePaiement,
  MontantXaf,
  StatutCommande,
  StatutPaiementCommande,
} from '@resto/contracts';
import { Base } from '../db/base.js';
import type { DocCommande, DocCompteur, DocVerrouEspeces } from '../db/collections.js';
import { annulableLe, type Retard, type Temps } from '../domaine/estimation.js';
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
  /** Bon de retard déduit de `total`. */
  reduction?: MontantXaf;
  livraison?: Livraison;
  table?: string;
  historique: { statut: StatutCommande; le: IsoDateTime; motif?: string }[];
  /** Trajet estimé du restaurant au client, en minutes (livraison seulement). */
  trajetMinutes?: number;
  /** À partir de l'acceptation : temps choisi, heure où le plat sera prêt, heure annoncée au client. */
  preparationMinutes?: number;
  preteVers?: IsoDateTime;
  promiseLe?: IsoDateTime;
  arriveeVers?: IsoDateTime;
  /** Commande acceptée mais pas commencée : le client peut l'annuler à partir de cette heure. */
  annulableLe?: IsoDateTime;
  /** Livrée en retard : visible du restaurateur et de l'admin seulement. */
  retard?: Retard;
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
  /** Bon utilisé pour payer cette commande. */
  bonId?: string;
  temps: Temps;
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
  reduction?: { bonId: string; montant: MontantXaf; aChargeRestaurantId?: string };
  livraison?: Livraison;
  table?: string;
  delaiPreparation: number;
  trajetMinutes: number;
}

const commandes = (a: Acces) => a.col<DocCommande>('commandes');

/** Statuts où plus rien n'est attendu. */
const STATUTS_TERMINES: StatutCommande[] = ['refusee', 'livree', 'servie', 'annulee', 'non_remise'];

/** Statuts où une heure annoncée au client peut encore être dépassée. */
const STATUTS_ATTENDUS: StatutCommande[] = ['acceptee', 'en_preparation', 'prete', 'en_route'];
/** Une commande oubliée ouverte n'est plus surveillée. */
const SURVEILLANCE_MS = 6 * 3_600_000;

/** Retire la commission et le détail du retard : l'objet `Commande` du client ne les expose pas. */
export function versApi(c: CommandeStockee): Commande {
  const { retard: _retard, ...commande } = versApiPro(c);
  return commande;
}

/** Pour le restaurateur et l'admin : avec le retard et sa répartition. */
export function versApiPro(c: CommandeStockee): Commande {
  const { commission: _commission, course: _course, bonId: _bonId, temps: _temps, ...commande } = c;
  return commande;
}

const CHAMPS_TEMPS = {
  delaiPreparation: 'delai_preparation',
  trajetMinutes: 'trajet_minutes',
  preparationMinutes: 'preparation_minutes',
  preteVers: 'prete_vers',
  preteVersInitiale: 'prete_vers_initiale',
  promiseLe: 'promise_le',
  arriveeVers: 'arrivee_vers',
  retardsPrevenus: 'retards_prevenus',
  courseAccepteeLe: 'course_acceptee_le',
  recupereeLe: 'recuperee_le',
} as const satisfies Record<keyof Temps, keyof DocCommande>;

@Injectable()
export class DepotCommandes {
  constructor(readonly base: Base) {}

  /** Prochain numéro du restaurant ; réserve son compteur jusqu'à la fin de la transaction. */
  async prochaineSequence(c: Acces, restaurantId: string): Promise<number> {
    const compteur = await c
      .col<DocCompteur>('compteurs_numeros')
      .modifierEtLire({ _id: restaurantId }, { $inc: { dernier: 1 } }, { upsert: true });
    return compteur!.dernier;
  }

  async inserer(c: Acces, n: NouvelleCommande, parUtilisateurId: string) {
    const sequence = await this.prochaineSequence(c, n.restaurantId);
    const maintenant = new Date();
    const doc: DocCommande = {
      _id: n.id,
      restaurant_id: n.restaurantId,
      sequence,
      numero: formaterNumero(sequence),
      restaurant_nom: n.restaurantNom,
      client_id: n.clientId,
      mode: n.mode,
      mode_paiement: n.modePaiement,
      statut_paiement: n.statutPaiement,
      statut: 'recue',
      sous_total: n.sousTotal,
      frais_livraison: n.fraisLivraison,
      total: n.total,
      commission: n.commission,
      livraison: n.livraison ? enJson(n.livraison) : null,
      table_numero: n.table ?? null,
      course_id: null,
      livreur_id: null,
      statut_course: null,
      delai_preparation: n.delaiPreparation,
      trajet_minutes: n.trajetMinutes,
      preparation_minutes: null,
      prete_vers: null,
      prete_vers_initiale: null,
      promise_le: null,
      arrivee_vers: null,
      retards_prevenus: null,
      course_acceptee_le: null,
      recuperee_le: null,
      retard: null,
      reduction: n.reduction
        ? {
            bon_id: n.reduction.bonId,
            montant: n.reduction.montant,
            a_charge_restaurant_id: n.reduction.aChargeRestaurantId ?? null,
          }
        : null,
      signalement_annule: false,
      lignes: n.lignes.map((l) => ({
        plat_id: l.platId,
        nom: l.nom,
        prix_unitaire: l.prixUnitaire,
        quantite: l.quantite,
        note: l.note ?? null,
      })),
      historique: [
        {
          ancien: null,
          nouveau: 'recue',
          par_utilisateur_id: parUtilisateurId,
          motif: null,
          le: maintenant,
        },
      ],
      cree_le: maintenant,
      modifie_le: maintenant,
    };
    await commandes(c).inserer(doc);
    return versCommande(doc);
  }

  private async modifier(c: Acces, id: string, champs: Partial<DocCommande>) {
    await commandes(c).modifier({ _id: id }, { $set: { ...champs, modifie_le: new Date() } });
  }

  /** Change le statut et l'ajoute à l'historique. */
  async changerStatut(
    c: Acces,
    id: string,
    ancien: StatutCommande,
    nouveau: StatutCommande,
    parUtilisateurId: string,
    motif?: string,
  ) {
    const le = new Date();
    await commandes(c).modifier(
      { _id: id },
      {
        $set: { statut: nouveau, modifie_le: le },
        $push: {
          historique: {
            ancien,
            nouveau,
            par_utilisateur_id: parUtilisateurId,
            motif: motif ?? null,
            le,
          },
        },
      },
    );
  }

  async changerStatutPaiement(c: Acces, id: string, statut: StatutPaiementCommande) {
    await this.modifier(c, id, { statut_paiement: statut });
  }

  async enregistrerCourse(c: Acces, id: string, course: CourseSuivie) {
    await this.modifier(c, id, {
      course_id: course.courseId,
      livreur_id: course.livreurId ?? null,
      statut_course: course.statut,
    });
  }

  async majTemps(c: Acces, id: string, temps: { [K in keyof Temps]?: Temps[K] | null }) {
    const champs = Object.fromEntries(
      Object.entries(temps).map(([cle, v]) => [CHAMPS_TEMPS[cle as keyof Temps], v ?? null]),
    ) as Partial<DocCommande>;
    if (Object.keys(champs).length) await this.modifier(c, id, champs);
  }

  async enregistrerRetard(c: Acces, id: string, r: Retard) {
    await this.modifier(c, id, {
      retard: {
        minutes: r.minutes,
        restaurant_minutes: r.restaurantMinutes,
        livreur_minutes: r.livreurMinutes,
      },
    });
  }

  /** Commandes dont l'heure annoncée est passée et dont le client n'a pas été trop prévenu. */
  async commandesEnRetard(maintenant: Date, prevenusMax: number): Promise<string[]> {
    const docs = await commandes(this.base.acces).trouver(
      {
        statut: { $in: STATUTS_ATTENDUS },
        arrivee_vers: { $lt: maintenant, $gt: new Date(maintenant.getTime() - SURVEILLANCE_MS) },
        retards_prevenus: { $lt: prevenusMax },
      },
      { projection: { _id: 1, mode: 1, statut: 1 }, sort: { arrivee_vers: 1 }, limit: 200 },
    );
    return docs.filter((d) => d.statut !== 'prete' || d.mode === 'livraison').map((d) => d._id);
  }

  /** Même règle que `commandesEnRetard`, sur une commande relue sous verrou. */
  estEnRetard(c: CommandeStockee, maintenant: Date, prevenusMax: number): boolean {
    return (
      STATUTS_ATTENDUS.includes(c.statut) &&
      // Prête sur place ou à emporter : c'est le client qu'on attend.
      (c.statut !== 'prete' || c.mode === 'livraison') &&
      c.temps.arriveeVers !== undefined &&
      c.temps.arriveeVers < maintenant &&
      (c.temps.retardsPrevenus ?? 0) < prevenusMax
    );
  }

  /** Dernière commande `livree` ou `servie` du client dans ce restaurant (avis). */
  async derniereCommandeTerminee(clientId: string, restaurantId: string) {
    const c = await commandes(this.base.acces).un(
      {
        client_id: clientId,
        restaurant_id: restaurantId,
        statut: { $in: ['livree', 'servie'] },
      },
      { sort: { cree_le: -1 }, projection: { _id: 1 } },
    );
    return c?._id ?? null;
  }

  /** Livraisons `non_remise` retenues contre le client. */
  compterSignalements(clientId: string): Promise<number> {
    return commandes(this.base.acces).compter({
      client_id: clientId,
      statut: 'non_remise',
      signalement_annule: false,
    });
  }

  /** Fait attendre les autres commandes en espèces du client jusqu'à la fin de la transaction. */
  async verrouillerEspeces(c: Acces, clientId: string) {
    await c
      .col<DocVerrouEspeces>('verrous_especes')
      .modifierEtLire({ _id: clientId }, { $set: { le: new Date() } }, { upsert: true });
  }

  /**
   * Achats payés en ligne et reçus depuis la dernière commande en espèces du client. Une commande en
   * espèces refusée ou annulée ne compte pas ; un achat remboursé non plus.
   */
  async compterAchatsEnLigne(clientId: string, c: Acces = this.base.acces): Promise<number> {
    const derniere = await commandes(c).un(
      {
        client_id: clientId,
        mode_paiement: 'especes',
        statut: { $nin: ['refusee', 'annulee'] },
      },
      { sort: { cree_le: -1 } },
    );
    const recu = {
      nouveau: { $in: ['livree', 'servie'] as StatutCommande[] },
      ...(derniere ? { le: { $gt: derniere.cree_le } } : {}),
    };
    return commandes(c).compter({
      client_id: clientId,
      mode_paiement: 'mobile_money',
      statut_paiement: 'reussi',
      historique: { $elemMatch: recu },
    });
  }

  async annulerSignalement(c: Acces, commandeId: string) {
    await this.modifier(c, commandeId, { signalement_annule: true });
  }

  /** Commandes non terminées où l'utilisateur est client ou livreur, ou d'un des restaurants donnés. */
  compterEnCours(utilisateurId: string, restaurantIds: readonly string[]): Promise<number> {
    const enCours = { statut: { $nin: STATUTS_TERMINES } };
    return commandes(this.base.acces).compter({
      $or: [
        { client_id: utilisateurId, ...enCours },
        { restaurant_id: { $in: restaurantIds }, ...enCours },
        {
          livreur_id: utilisateurId,
          statut_course: { $in: ['proposee', 'acceptee', 'recuperee'] },
          ...enCours,
        },
      ],
    });
  }

  /**
   * Compte supprimé : les commandes du client restent pour la comptabilité (articles, montants,
   * quartier), sans adresse, téléphone, position ni note.
   */
  async anonymiserClient(c: Acces, clientId: string): Promise<void> {
    await commandes(c).modifierTous({ client_id: clientId }, [
      {
        $set: {
          'lignes.note': null,
          livraison: {
            $cond: [
              { $eq: ['$livraison', null] },
              null,
              { quartier: '$livraison.quartier', adresse: '', telephone: '' },
            ],
          },
          modifie_le: '$$NOW',
        },
      },
    ]);
  }

  /** `verrouiller` : réserve la commande jusqu'à la fin de la transaction `a`. */
  async lire(id: string, a: Acces = this.base.acces, verrouiller = false) {
    const doc = verrouiller
      ? await commandes(a).verrouiller({ _id: id })
      : await commandes(a).un({ _id: id });
    return doc ? versCommande(doc) : null;
  }

  private async page(filtre: Filter<DocCommande>, page: number, taillePage: number) {
    const [docs, total] = await Promise.all([
      commandes(this.base.acces).trouver(filtre, {
        sort: TRI,
        skip: (page - 1) * taillePage,
        limit: taillePage,
      }),
      commandes(this.base.acces).compter(filtre),
    ]);
    return { elements: docs.map(versCommande), total };
  }

  listerParClient(clientId: string, page: number, taillePage: number) {
    return this.page({ client_id: clientId }, page, taillePage);
  }

  async listerParRestaurant(restaurantId: string, filtres: Filtres) {
    const docs = await commandes(this.base.acces).trouver(
      { restaurant_id: restaurantId, ...versFiltre(filtres) },
      { sort: TRI, limit: 500 },
    );
    return docs.map(versCommande);
  }

  /** Toutes les commandes (admin), plus récentes d'abord, avec filtres et pagination. */
  listerAdmin(filtres: Filtres & { restaurantId?: string }, page: number, taillePage: number) {
    return this.page(
      {
        ...versFiltre(filtres),
        ...(filtres.restaurantId ? { restaurant_id: filtres.restaurantId } : {}),
      },
      page,
      taillePage,
    );
  }
}

/** Plus récentes d'abord ; l'id départage, pour des pages stables. */
const TRI = { cree_le: -1, _id: 1 } as const;

/** Bornes : `debut` inclus, `fin` exclue. */
interface Filtres {
  statuts?: StatutCommande[];
  debut?: Date;
  fin?: Date;
}

function versFiltre(f: Filtres): Filter<DocCommande> {
  return {
    ...(f.statuts?.length ? { statut: { $in: f.statuts } } : {}),
    ...(f.debut || f.fin
      ? {
          cree_le: { ...(f.debut ? { $gte: f.debut } : {}), ...(f.fin ? { $lt: f.fin } : {}) },
        }
      : {}),
  };
}

function versTemps(d: DocCommande): Temps {
  return Object.fromEntries(
    Object.entries(CHAMPS_TEMPS)
      .map(([cle, champ]) => [cle, d[champ] ?? undefined])
      .filter(([, v]) => v !== undefined),
  ) as Temps;
}

function versCommande(d: DocCommande): CommandeStockee {
  const temps = versTemps(d);
  const annulable = d.statut === 'acceptee' ? annulableLe(temps) : undefined;
  return {
    id: d._id,
    numero: d.numero,
    restaurantId: d.restaurant_id,
    restaurantNom: d.restaurant_nom,
    clientId: d.client_id,
    mode: d.mode,
    modePaiement: d.mode_paiement,
    statutPaiement: d.statut_paiement,
    statut: d.statut,
    lignes: d.lignes.map((l) => ({
      platId: l.plat_id,
      nom: l.nom,
      prixUnitaire: l.prix_unitaire,
      quantite: l.quantite,
      ...(l.note ? { note: l.note } : {}),
    })),
    sousTotal: d.sous_total,
    fraisLivraison: d.frais_livraison,
    total: d.total,
    commission: d.commission,
    ...(d.reduction ? { reduction: d.reduction.montant, bonId: d.reduction.bon_id } : {}),
    ...(d.livraison ? { livraison: d.livraison } : {}),
    ...(d.table_numero ? { table: d.table_numero } : {}),
    ...(d.course_id && d.statut_course
      ? {
          course: {
            courseId: d.course_id,
            statut: d.statut_course,
            ...(d.livreur_id ? { livreurId: d.livreur_id } : {}),
          },
        }
      : {}),
    historique: d.historique.map((h) => ({
      statut: h.nouveau,
      le: h.le.toISOString(),
      ...(h.motif ? { motif: h.motif } : {}),
    })),
    temps,
    ...(d.mode === 'livraison' && temps.trajetMinutes !== undefined
      ? { trajetMinutes: temps.trajetMinutes }
      : {}),
    ...(temps.preparationMinutes !== undefined
      ? { preparationMinutes: temps.preparationMinutes }
      : {}),
    ...(temps.preteVers ? { preteVers: temps.preteVers.toISOString() } : {}),
    ...(temps.promiseLe ? { promiseLe: temps.promiseLe.toISOString() } : {}),
    ...(temps.arriveeVers ? { arriveeVers: temps.arriveeVers.toISOString() } : {}),
    ...(annulable ? { annulableLe: annulable.toISOString() } : {}),
    ...(d.retard
      ? {
          retard: {
            minutes: d.retard.minutes,
            restaurantMinutes: d.retard.restaurant_minutes,
            livreurMinutes: d.retard.livreur_minutes,
          },
        }
      : {}),
    creeLe: d.cree_le.toISOString(),
  };
}
