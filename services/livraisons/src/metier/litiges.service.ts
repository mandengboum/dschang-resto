import { Injectable, Logger, OnApplicationBootstrap, OnApplicationShutdown } from '@nestjs/common';
import { ajouterEvenement } from '@resto/base-mongo';
import {
  DELAI_PROBLEME_MINUTES,
  DISTANCE_PROBLEME_METRES,
  JOURS_RECLAMATION,
  type MotifReclamation,
  type StatutReclamation,
  type TypeProbleme,
} from '@resto/contracts';
import { randomUUID } from 'node:crypto';
import { DepotLitiges, type Reclamation } from '../depot-litiges.js';
import { Depot, type Course } from '../depot.js';
import { distanceMetres, type Position } from '../domaine/distance.js';
import { ErreurMetier } from '../http/erreurs.js';
import { exigerRole, type Identite } from '../http/identite.js';
import { CoursesService, demanderVersement, enregistrerStatut } from './courses.service.js';

/** Un gain retenu par une réclamation est revu à cet intervalle. */
const REVOIR_GAIN_MS = 3_600_000;

export interface SaisieProbleme {
  type: TypeProbleme;
  photoUrl: string;
  position: Position;
  especesEncaissees?: number;
}

const base = (k: Course) => ({
  courseId: k.id,
  commandeId: k.commandeId,
  restaurantId: k.restaurantId,
  clientId: k.clientId,
});

/**
 * Livraison qui se passe mal, sans attendre l'admin :
 * - le livreur signale un client absent, qui refuse le code ou qui a gardé le repas ;
 * - la course se clôt seule en `non_remise` et le gain du livreur est compté ;
 * - le client peut réclamer, et l'admin tranche quand il est disponible.
 */
@Injectable()
export class LitigesService implements OnApplicationBootstrap, OnApplicationShutdown {
  private readonly logger = new Logger('Litiges');
  private minuterie?: NodeJS.Timeout;

  constructor(
    private readonly depot: Depot,
    private readonly litiges: DepotLitiges,
    private readonly courses: CoursesService,
  ) {}

  onApplicationBootstrap() {
    const intervalle = Number(process.env.PROBLEMES_INTERVALLE_MS ?? 15_000);
    if (intervalle > 0) {
      this.minuterie = setInterval(() => {
        void this.cloreEcheances().catch((e: Error) =>
          this.logger.warn(`Clôture des courses : ${e.message}`),
        );
        void this.verserGainsEchus().catch((e: Error) =>
          this.logger.warn(`Gains retenus : ${e.message}`),
        );
      }, intervalle);
      this.minuterie.unref();
    }
  }

  onApplicationShutdown() {
    clearInterval(this.minuterie);
  }

  // ---- Livreur ----

  async signalerProbleme(
    identite: Identite,
    courseId: string,
    saisie: SaisieProbleme,
    correlationId?: string,
  ) {
    await this.depot.base.transaction(async (c) => {
      const k = await this.depot.lireCourse(courseId, c, true);
      if (!k || k.livreurId !== identite.utilisateurId) {
        throw new ErreurMetier('COURSE_INTROUVABLE');
      }
      if (k.statut !== 'recuperee') {
        throw new ErreurMetier('TRANSITION_INTERDITE', { de: k.statut, vers: 'non_remise' });
      }
      const deja = await this.litiges.lireProbleme(k.id, c);
      // Pendant l'attente, seul « repas pris » apporte du nouveau : le délai ne repart pas à zéro.
      if (deja && saisie.type !== 'repas_pris') throw new ErreurMetier('PROBLEME_DEJA_SIGNALE');

      const adresse = k.livraison?.position;
      const distance = adresse ? distanceMetres(saisie.position, adresse) : undefined;
      if (distance !== undefined && distance > DISTANCE_PROBLEME_METRES) {
        throw new ErreurMetier('TROP_LOIN_DU_CLIENT', {
          distanceMetres: distance,
          maximumMetres: DISTANCE_PROBLEME_METRES,
        });
      }

      const immediat = saisie.type === 'repas_pris';
      const echeance = new Date(Date.now() + (immediat ? 0 : DELAI_PROBLEME_MINUTES * 60_000));
      await this.litiges.enregistrerProbleme(c, {
        courseId: k.id,
        livreurId: identite.utilisateurId,
        clientId: k.clientId,
        type: saisie.type,
        statut: immediat ? 'clos' : 'attente',
        photoUrl: saisie.photoUrl,
        position: saisie.position,
        ...(distance !== undefined ? { distanceMetres: distance } : {}),
        echeance,
      });
      if (immediat) {
        await enregistrerStatut(
          this.depot,
          c,
          k,
          'non_remise',
          identite.utilisateurId,
          {
            especesEncaissees: k.modePaiement === 'especes' ? (saisie.especesEncaissees ?? 0) : 0,
            note: saisie.type,
            probleme: saisie.type,
          },
          correlationId,
        );
      } else {
        await ajouterEvenement(
          c,
          'livraisons.probleme.signale',
          {
            ...base(k),
            livreurId: identite.utilisateurId,
            type: saisie.type,
            echeance: echeance.toISOString(),
          },
          correlationId,
        );
      }
    });
    return this.courses.vueLivreur(courseId);
  }

  /** Clôt les courses dont le client n'a pas donné son code à temps. Renvoie leur nombre. */
  async cloreEcheances(): Promise<number> {
    let closes = 0;
    for (const id of await this.litiges.echues()) {
      const close = await this.depot.base.transaction(async (c) => {
        const k = await this.depot.lireCourse(id, c, true);
        const p = await this.litiges.lireProbleme(id, c);
        // Relu sous verrou : le code a pu être saisi, ou une autre instance passer, entre-temps.
        if (!k || k.statut !== 'recuperee' || p?.statut !== 'attente') return false;
        await this.litiges.changerStatutProbleme(c, id, 'attente', 'clos');
        await enregistrerStatut(this.depot, c, k, 'non_remise', undefined, {
          especesEncaissees: 0,
          note: p.type,
          probleme: p.type,
        });
        return true;
      });
      if (close) closes++;
    }
    return closes;
  }

  /**
   * Demande le versement des gains retenus dont le délai est passé. Une réclamation encore ouverte les
   * retient jusqu'à la décision de l'admin. Renvoie le nombre de versements demandés.
   */
  async verserGainsEchus(maintenant = new Date()): Promise<number> {
    let demandes = 0;
    for (const id of await this.depot.gainsEchus(maintenant)) {
      const demande = await this.depot.base.transaction(async (c) => {
        const k = await this.depot.lireCourse(id, c, true);
        // Relu sous verrou : une autre instance a pu passer entre-temps.
        if (k?.gain?.versement !== 'retenu') return false;
        if (await this.depot.reclamationOuverte(c, id)) {
          await this.depot.majGain(c, id, {
            versement: 'retenu',
            versementLe: new Date(maintenant.getTime() + REVOIR_GAIN_MS),
          });
          return false;
        }
        await demanderVersement(this.depot, c, { ...k, gain: k.gain });
        return true;
      });
      if (demande) demandes++;
    }
    return demandes;
  }

  // ---- Client ----

  async reclamer(
    identite: Identite,
    commandeId: string,
    saisie: { motif: MotifReclamation; description?: string; photoUrl?: string },
    correlationId?: string,
  ): Promise<Reclamation> {
    const k = await this.depot.lireCourseParCommande(commandeId);
    if (!k || k.clientId !== identite.utilisateurId) throw new ErreurMetier('COURSE_INTROUVABLE');
    const fin = k.livreeLe ?? k.nonRemiseLe;
    const ouverte = k.statut === 'recuperee' || k.statut === 'livree' || k.statut === 'non_remise';
    if (!ouverte || (fin && Date.now() - Date.parse(fin) > JOURS_RECLAMATION * 86_400_000)) {
      throw new ErreurMetier('RECLAMATION_IMPOSSIBLE', { statut: k.statut });
    }
    const id = randomUUID();
    await this.depot.base.transaction(async (c) => {
      const inseree = await this.litiges.insererReclamation(c, {
        id,
        courseId: k.id,
        clientId: k.clientId,
        ...saisie,
      });
      if (!inseree) throw new ErreurMetier('RECLAMATION_EXISTANTE');
      await ajouterEvenement(
        c,
        'livraisons.reclamation.ouverte',
        { reclamationId: id, ...base(k), motif: saisie.motif },
        correlationId,
      );
    });
    return (await this.litiges.lireReclamation(id))!;
  }

  // ---- Admin ----

  /** Réclamation avec tout ce qu'il faut pour trancher : la course, les preuves et les antécédents. */
  private async pourAdmin(r: Reclamation) {
    const k = (await this.depot.lireCourse(r.courseId))!;
    const suivi = k.livreurId ? await this.litiges.surveillance([k.livreurId]) : undefined;
    return {
      ...r,
      course: await this.courses.vueAdmin(k),
      modePaiement: k.modePaiement,
      signalementsClient: await this.litiges.signalementsClient(k.clientId),
      nonRemisesLivreur: (k.livreurId && suivi?.get(k.livreurId)?.nonRemises) || 0,
    };
  }

  async listerReclamations(identite: Identite, statut?: StatutReclamation) {
    exigerRole(identite, 'admin');
    const liste = [];
    for (const r of await this.litiges.listerReclamations(statut)) {
      liste.push(await this.pourAdmin(r));
    }
    return liste;
  }

  /**
   * Acceptée : une livraison `non_remise` ne compte plus contre le client ; l'admin choisit de rembourser
   * (Mobile Money seulement) et de retirer le gain du livreur. Refusée : rien ne change.
   */
  async trancher(
    identite: Identite,
    id: string,
    d: {
      decision: 'acceptee' | 'refusee';
      reponse?: string;
      rembourser: boolean;
      retirerGain: boolean;
    },
    correlationId?: string,
  ) {
    exigerRole(identite, 'admin');
    const lue = await this.litiges.lireReclamation(id);
    if (!lue) throw new ErreurMetier('RECLAMATION_INTROUVABLE');
    await this.depot.base.transaction(async (c) => {
      const k = (await this.depot.lireCourse(lue.courseId, c, true))!;
      const r = (await this.litiges.lireReclamation(id, c, true))!;
      if (r.statut !== 'ouverte') {
        throw new ErreurMetier('TRANSITION_INTERDITE', { de: r.statut, vers: d.decision });
      }
      // Une course en cours finit d'abord : le livreur peut encore remettre le repas.
      if (k.statut === 'recuperee') {
        throw new ErreurMetier('TRANSITION_INTERDITE', { de: k.statut, vers: d.decision });
      }
      const acceptee = d.decision === 'acceptee';
      if (!acceptee && (d.rembourser || d.retirerGain)) {
        throw new ErreurMetier('VALIDATION', {
          champs: { decision: 'acceptee requis pour rembourser ou retirer le gain' },
        });
      }
      if (d.rembourser && k.modePaiement !== 'mobile_money') {
        throw new ErreurMetier('VALIDATION', {
          champs: { rembourser: 'commande en espèces : rien à rendre par l’application' },
        });
      }
      await this.litiges.trancher(c, id, {
        statut: d.decision,
        ...(d.reponse ? { reponse: d.reponse } : {}),
        remboursee: d.rembourser,
        gainRetire: d.retirerGain,
        adminId: identite.utilisateurId,
      });
      if (d.retirerGain) await this.litiges.retirerGain(c, k.id);
      if (k.gain?.versement === 'retenu') {
        // Un gain déjà versé ne se reprend pas ; un gain retenu est annulé, ou libéré s'il est dû.
        if (d.retirerGain) {
          await this.depot.majGain(c, k.id, { versement: 'annule', versementLe: null });
        } else if (k.statut === 'livree') {
          await demanderVersement(this.depot, c, { ...k, gain: k.gain }, correlationId);
        }
      }
      const annulerSignalement = acceptee && k.statut === 'non_remise';
      if (annulerSignalement) {
        await this.litiges.changerStatutProbleme(c, k.id, 'clos', 'annule');
      }
      await ajouterEvenement(
        c,
        'livraisons.reclamation.tranchee',
        {
          reclamationId: id,
          ...base(k),
          adminId: identite.utilisateurId,
          decision: d.decision,
          annulerSignalement,
          rembourser: d.rembourser,
          ...(d.reponse ? { reponse: d.reponse } : {}),
        },
        correlationId,
      );
    });
    return this.pourAdmin((await this.litiges.lireReclamation(id))!);
  }
}
