import { Inject, Injectable } from '@nestjs/common';
import { ajouterEvenement, type Acces } from '@resto/base-mongo';
import {
  minutesTrajet,
  PREPARATION_PAR_DEFAUT_MINUTES,
  ACHATS_EN_LIGNE_AVANT_ESPECES,
  SIGNALEMENTS_BLOCAGE,
  SIGNALEMENTS_SANS_ESPECES,
  type ModeCommande,
  type ModePaiement,
  type StatutCommande,
} from '@resto/contracts';
import { listerBons, utiliserBon, type Bon } from '../bons/bons.js';
import { randomUUID } from 'node:crypto';
import { tempsAjoute } from '../domaine/estimation.js';
import { figerCommande, type LigneSaisie } from '../domaine/prix.js';
import {
  refusTransition,
  statutPaiementInitial,
  STATUTS_AVEC_MOTIF,
  STATUTS_LIVRAISON,
  type Acteur,
} from '../domaine/statuts.js';
import { bornesJourLocal } from '../domaine/temps.js';
import { ErreurMetier } from '../http/erreurs.js';
import { estAdmin, exigerRole, type Identite } from '../http/identite.js';
import { SOURCE_RESTAURANTS, type SourceRestaurants } from '../restaurants/source-restaurants.js';
import {
  DepotCommandes,
  versApi,
  versApiPro,
  type Commande,
  type CommandeStockee,
  type Livraison,
} from './depot.js';
import { annoncerEstimation, appliquerStatut, appliquerStatutPaiement } from './transitions.js';

export interface DemandeCommande {
  restaurantId: string;
  mode: ModeCommande;
  modePaiement: ModePaiement;
  lignes: LigneSaisie[];
  livraison?: Livraison;
  table?: string;
  /** Bon de retard à déduire (Mobile Money seulement). */
  bonId?: string;
}

export interface EtatEspeces {
  disponible: boolean;
  achatsRequis: number;
  achatsManquants: number;
  raison?: 'achats' | 'non_remises';
}

/** Achats en ligne demandés avant chaque paiement en espèces ; 0 : espèces toujours permises. */
function achatsRequis(): number {
  const n = Number(process.env.ACHATS_EN_LIGNE_AVANT_ESPECES || ACHATS_EN_LIGNE_AVANT_ESPECES);
  return Number.isInteger(n) && n >= 0 ? n : ACHATS_EN_LIGNE_AVANT_ESPECES;
}

@Injectable()
export class CommandesService {
  constructor(
    private readonly depot: DepotCommandes,
    @Inject(SOURCE_RESTAURANTS) private readonly restaurants: SourceRestaurants,
  ) {}

  /** Restaurateur propriétaire du restaurant, ou admin. */
  private async estGestionnaire(identite: Identite, restaurantId: string): Promise<boolean> {
    if (estAdmin(identite)) return true;
    if (!identite.roles.includes('restaurateur')) return false;
    return this.restaurants.estProprietaire(restaurantId, identite.utilisateurId);
  }

  /** GET /commandes/especes : le client peut-il payer sa prochaine commande en espèces ? */
  async etatEspeces(identite: Identite): Promise<EtatEspeces> {
    exigerRole(identite, 'client');
    const requis = achatsRequis();
    const signalements = await this.depot.compterSignalements(identite.utilisateurId);
    if (signalements >= SIGNALEMENTS_SANS_ESPECES) {
      return {
        disponible: false,
        achatsRequis: requis,
        achatsManquants: 0,
        raison: 'non_remises',
      };
    }
    const achatsManquants = await this.achatsManquants(identite.utilisateurId, requis);
    return {
      disponible: achatsManquants === 0,
      achatsRequis: requis,
      achatsManquants,
      ...(achatsManquants > 0 ? { raison: 'achats' as const } : {}),
    };
  }

  private async achatsManquants(clientId: string, requis: number, c?: Acces): Promise<number> {
    if (requis === 0) return 0;
    return Math.max(0, requis - (await this.depot.compterAchatsEnLigne(clientId, c)));
  }

  async passer(
    identite: Identite,
    demande: DemandeCommande,
    correlationId?: string,
  ): Promise<Commande> {
    exigerRole(identite, 'client');
    const signalements = await this.depot.compterSignalements(identite.utilisateurId);
    if (signalements >= SIGNALEMENTS_BLOCAGE) throw new ErreurMetier('CLIENT_BLOQUE');
    if (signalements >= SIGNALEMENTS_SANS_ESPECES && demande.modePaiement === 'especes') {
      throw new ErreurMetier('ESPECES_REFUSEES');
    }
    const platIds = [...new Set(demande.lignes.map((l) => l.platId.toLowerCase()))];
    const carte = await this.restaurants.verifierCarte(demande.restaurantId, platIds);
    if (!carte) throw new ErreurMetier('RESTAURANT_INTROUVABLE');
    const montants = figerCommande(
      carte,
      demande.mode,
      demande.lignes,
      demande.livraison?.quartier,
      demande.modePaiement,
    );

    // Les espèces ne passent pas par la plateforme : elle ne pourrait pas rendre la réduction au restaurant.
    if (demande.bonId && demande.modePaiement !== 'mobile_money') {
      throw new ErreurMetier('BON_INVALIDE', { modePaiement: demande.modePaiement });
    }
    const id = randomUUID();
    const requis = achatsRequis();
    const commande = await this.depot.base.transaction(async (c) => {
      if (demande.modePaiement === 'especes' && requis > 0) {
        await this.depot.verrouillerEspeces(c, identite.utilisateurId);
        const achatsManquants = await this.achatsManquants(identite.utilisateurId, requis, c);
        if (achatsManquants > 0) {
          throw new ErreurMetier('ESPECES_APRES_ACHATS', { achatsManquants });
        }
      }
      const reduction = demande.bonId
        ? await utiliserBon(c, {
            bonId: demande.bonId,
            clientId: identite.utilisateurId,
            parCommandeId: id,
            total: montants.total,
          })
        : undefined;
      const creee = await this.depot.inserer(
        c,
        {
          id,
          restaurantId: demande.restaurantId,
          restaurantNom: carte.nom,
          clientId: identite.utilisateurId,
          mode: demande.mode,
          modePaiement: demande.modePaiement,
          statutPaiement: statutPaiementInitial(demande.modePaiement),
          ...montants,
          ...(reduction ? { reduction, total: montants.total - reduction.montant } : {}),
          ...(demande.mode === 'livraison' && demande.livraison
            ? { livraison: demande.livraison }
            : {}),
          delaiPreparation: carte.delaiPreparationMinutes ?? PREPARATION_PAR_DEFAUT_MINUTES,
          trajetMinutes:
            demande.mode === 'livraison'
              ? minutesTrajet(carte.position, demande.livraison?.position)
              : 0,
          ...(demande.mode === 'sur_place' && demande.table ? { table: demande.table } : {}),
        },
        identite.utilisateurId,
      );
      await ajouterEvenement(
        c,
        'commandes.commande.creee',
        {
          commandeId: creee.id,
          restaurantId: creee.restaurantId,
          clientId: creee.clientId,
          mode: creee.mode,
          modePaiement: creee.modePaiement,
          sousTotal: creee.sousTotal,
          fraisLivraison: creee.fraisLivraison,
          total: creee.total,
          commission: creee.commission,
          lignes: creee.lignes.map((l) => ({
            platId: l.platId,
            nom: l.nom,
            quantite: l.quantite,
            prixUnitaire: l.prixUnitaire,
          })),
          ...(reduction ? { reduction } : {}),
        },
        correlationId,
      );
      return creee;
    });
    return versApi(commande);
  }

  /** Commande visible par son client, le restaurateur du restaurant ou un admin ; sinon 404. */
  async lire(identite: Identite, commandeId: string): Promise<Commande> {
    const commande = await this.depot.lire(commandeId);
    if (
      !commande ||
      (commande.clientId !== identite.utilisateurId &&
        !(await this.estGestionnaire(identite, commande.restaurantId)))
    ) {
      throw new ErreurMetier('COMMANDE_INTROUVABLE');
    }
    return versApi(commande);
  }

  /** Bons de retard du client, le plus proche de sa fin d'abord. */
  mesBons(identite: Identite): Promise<Bon[]> {
    return listerBons(this.depot.base.acces, identite.utilisateurId);
  }

  async listerMesCommandes(identite: Identite, page: number, taillePage: number) {
    const { elements, total } = await this.depot.listerParClient(
      identite.utilisateurId,
      page,
      taillePage,
    );
    return { elements: elements.map(versApi), page, taillePage, total };
  }

  async listerCommandesRestaurant(
    identite: Identite,
    restaurantId: string,
    filtres: { statuts?: StatutCommande[]; date?: string },
  ): Promise<Commande[]> {
    exigerRole(identite, 'restaurateur', 'admin');
    if (!(await this.estGestionnaire(identite, restaurantId))) {
      throw new ErreurMetier('NON_PROPRIETAIRE');
    }
    const commandes = await this.depot.listerParRestaurant(restaurantId, {
      ...(filtres.statuts ? { statuts: filtres.statuts } : {}),
      ...(filtres.date ? bornesJourLocal(filtres.date) : {}),
    });
    return commandes.map(versApiPro);
  }

  /** GET /admin/commandes : toutes les commandes, plus récentes d'abord (admin seulement). */
  async listerCommandesAdmin(
    identite: Identite,
    filtres: { statuts?: StatutCommande[]; restaurantId?: string; du?: string; au?: string },
    page: number,
    taillePage: number,
  ) {
    exigerRole(identite, 'admin');
    const { elements, total } = await this.depot.listerAdmin(
      {
        ...(filtres.statuts?.length ? { statuts: filtres.statuts } : {}),
        ...(filtres.restaurantId ? { restaurantId: filtres.restaurantId } : {}),
        // Bornes en heure de Dschang : de `du` 00:00 inclus au lendemain de `au` 00:00 exclu.
        ...(filtres.du ? { debut: bornesJourLocal(filtres.du).debut } : {}),
        ...(filtres.au ? { fin: bornesJourLocal(filtres.au).fin } : {}),
      },
      page,
      taillePage,
    );
    return { elements: elements.map(versApiPro), page, taillePage, total };
  }

  /** Restaurateur ou admin : le plat prendra `minutes` de plus ; le client reçoit la nouvelle heure. */
  async ajouterTemps(
    identite: Identite,
    commandeId: string,
    minutes: number,
    correlationId?: string,
  ): Promise<Commande> {
    const actuelle = await this.depot.lire(commandeId);
    if (!actuelle) throw new ErreurMetier('COMMANDE_INTROUVABLE');
    if (!(await this.estGestionnaire(identite, actuelle.restaurantId))) {
      throw new ErreurMetier(
        identite.roles.includes('restaurateur') ? 'NON_PROPRIETAIRE' : 'COMMANDE_INTROUVABLE',
      );
    }
    await this.depot.base.transaction(async (c) => {
      const cmd = (await this.depot.lire(commandeId, c, true))!;
      if (cmd.statut !== 'acceptee' && cmd.statut !== 'en_preparation') {
        throw new ErreurMetier('TRANSITION_INTERDITE', { de: cmd.statut, vers: cmd.statut });
      }
      const champs = tempsAjoute(cmd.temps, cmd.mode, minutes, new Date());
      await this.depot.majTemps(c, commandeId, champs);
      const apres = { ...cmd, temps: { ...cmd.temps, ...champs } };
      await annoncerEstimation(c, apres, 'ajout', correlationId);
    });
    return versApi((await this.depot.lire(commandeId))!);
  }

  async changerStatut(
    identite: Identite,
    commandeId: string,
    vers: StatutCommande,
    motif: string | undefined,
    correlationId?: string,
    preparationMinutes?: number,
  ): Promise<Commande> {
    if (STATUTS_AVEC_MOTIF.includes(vers) && !motif) throw new ErreurMetier('MOTIF_REQUIS');
    const actuelle = await this.depot.lire(commandeId);
    if (!actuelle) throw new ErreurMetier('COMMANDE_INTROUVABLE');

    // Droits, vérifiés hors transaction pour ne pas garder de verrou pendant la requête NATS.
    const estClient = actuelle.clientId === identite.utilisateurId;
    const gestionnairePossible = identite.roles.some((r) => r === 'restaurateur' || r === 'admin');
    const livreurDeLaCourse =
      identite.roles.includes('livreur') &&
      actuelle.course?.livreurId?.toLowerCase() === identite.utilisateurId.toLowerCase();
    let acteur: Acteur;
    if (estClient && (vers === 'annulee' || !gestionnairePossible)) {
      acteur = 'client';
    } else if (livreurDeLaCourse && STATUTS_LIVRAISON.includes(vers)) {
      acteur = 'livreur';
    } else if (gestionnairePossible) {
      if (!(await this.estGestionnaire(identite, actuelle.restaurantId))) {
        if (!estClient) throw new ErreurMetier('NON_PROPRIETAIRE');
        acteur = 'client';
      } else {
        acteur = 'gestionnaire';
      }
    } else if (livreurDeLaCourse) {
      acteur = 'livreur';
    } else {
      // Ni le client, ni un gestionnaire, ni le livreur de la course : on ne révèle pas son existence.
      throw new ErreurMetier('COMMANDE_INTROUVABLE');
    }

    const maj = await this.depot.base.transaction(async (c) => {
      const cmd = (await this.depot.lire(commandeId, c, true))!;
      // Déjà fait par la course (événement de Livraisons) : même résultat, pas d'erreur.
      if (acteur === 'livreur' && cmd.statut === vers) return cmd;
      const refus = refusTransition(acteur, cmd, vers);
      if (refus?.code === 'ROLE_REQUIS') {
        throw new ErreurMetier(refus.code, {
          roles: acteur === 'livreur' ? ['restaurateur'] : ['restaurateur', 'livreur'],
        });
      }
      if (refus) {
        throw new ErreurMetier(refus.code, {
          de: cmd.statut,
          vers,
          ...(refus.raison ? { raison: refus.raison } : {}),
        });
      }
      const apres = await appliquerStatut(
        this.depot,
        c,
        cmd,
        vers,
        identite.utilisateurId,
        motif,
        correlationId,
        preparationMinutes,
      );
      // Retrait ou service en salle : les espèces sont encaissées ici ; en livraison, c'est la course qui le fait.
      return vers === 'servie' ? this.encaisserEspeces(c, apres, correlationId) : apres;
    });
    return versApi((await this.depot.lire(maj.id))!);
  }

  /** Commande en espèces livrée, retirée ou servie : l'argent est encaissé à la remise (`statutPaiement` → `reussi`). */
  async encaisserEspeces(
    c: Acces,
    cmd: CommandeStockee,
    correlationId?: string,
  ): Promise<CommandeStockee> {
    if (cmd.modePaiement !== 'especes' || cmd.statutPaiement === 'reussi') return cmd;
    return appliquerStatutPaiement(this.depot, c, cmd, 'reussi', correlationId);
  }
}
