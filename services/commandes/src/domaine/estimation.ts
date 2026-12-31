import {
  MARGE_ESTIMATION_MINUTES,
  PREPARATION_PAR_DEFAUT_MINUTES,
  RETARD_ANNULATION_MINUTES,
  TRAJET_PAR_DEFAUT_MINUTES,
  type ModeCommande,
  type StatutCommande,
} from '@resto/contracts';

/** Temps d'une commande. Les heures n'existent qu'à partir de l'acceptation. */
export interface Temps {
  /** Délai habituel du restaurant, retenu s'il n'en choisit pas un en acceptant. */
  delaiPreparation?: number;
  /** Trajet du restaurant au client ; 0 sans livraison. */
  trajetMinutes?: number;
  /** Temps choisi par le restaurant en acceptant. */
  preparationMinutes?: number;
  /** Heure où le plat doit être prêt ; `Initiale` ne bouge pas quand le restaurant ajoute du temps. */
  preteVers?: Date;
  preteVersInitiale?: Date;
  /** Heure annoncée à l'acceptation : le retard se mesure par rapport à elle. */
  promiseLe?: Date;
  /** Dernière heure annoncée, recalculée à chaque étape. */
  arriveeVers?: Date;
  /** Retards déjà annoncés au client. */
  retardsPrevenus?: number;
  courseAccepteeLe?: Date;
  recupereeLe?: Date;
}

/** Au-delà, une commande oubliée ouverte ne prévient plus le client. */
export const RETARDS_PREVENUS_MAX = 3;
/** Une étape qui repousse l'heure de moins que cela ne vaut pas une notification. */
const DECALAGE_ANNONCE_MINUTES = 5;
/** Temps laissé au livreur pour rejoindre le restaurant, une fois le plat prêt et la course acceptée. */
export const APPROCHE_MINUTES = 15;

const plus = (d: Date, minutes: number) => new Date(d.getTime() + minutes * 60_000);
const minutesEntre = (a: Date, b: Date) => Math.round((b.getTime() - a.getTime()) / 60_000);
const plusTard = (a: Date, b: Date) => (a > b ? a : b);

const trajetDe = (t: Temps, mode: ModeCommande) =>
  mode === 'livraison' ? (t.trajetMinutes ?? TRAJET_PAR_DEFAUT_MINUTES) : 0;

const arrivee = (pret: Date, t: Temps, mode: ModeCommande) =>
  plus(pret, trajetDe(t, mode) + MARGE_ESTIMATION_MINUTES);

/** Changement de statut : nouveaux temps, et s'il faut annoncer une heure plus tardive au client. */
export function tempsApres(
  t: Temps,
  mode: ModeCommande,
  vers: StatutCommande,
  maintenant: Date,
  preparationMinutes?: number,
): { champs: Temps; retard: boolean } {
  if (vers === 'acceptee') {
    const minutes = preparationMinutes ?? t.delaiPreparation ?? PREPARATION_PAR_DEFAUT_MINUTES;
    const preteVers = plus(maintenant, minutes);
    const arriveeVers = arrivee(preteVers, t, mode);
    return {
      champs: {
        preparationMinutes: minutes,
        preteVers,
        preteVersInitiale: preteVers,
        promiseLe: arriveeVers,
        arriveeVers,
        retardsPrevenus: 0,
      },
      retard: false,
    };
  }
  // Commande acceptée avant l'arrivée des estimations : rien à recalculer.
  if (!t.arriveeVers || (vers !== 'prete' && vers !== 'en_route')) {
    return { champs: {}, retard: false };
  }
  const pret = vers === 'prete' ? { preteVers: maintenant } : {};
  if (mode !== 'livraison') return { champs: { ...pret, arriveeVers: maintenant }, retard: false };
  const arriveeVers = arrivee(maintenant, t, mode);
  return {
    champs: { ...pret, arriveeVers },
    retard: arriveeVers > plus(t.arriveeVers, DECALAGE_ANNONCE_MINUTES),
  };
}

/** Le restaurant demande plus de temps, à partir de l'heure prévue ou de maintenant si elle est passée. */
export function tempsAjoute(
  t: Temps,
  mode: ModeCommande,
  minutes: number,
  maintenant: Date,
): { preteVers: Date; arriveeVers: Date } {
  const preteVers = plus(plusTard(t.preteVers ?? maintenant, maintenant), minutes);
  return { preteVers, arriveeVers: arrivee(preteVers, t, mode) };
}

/** L'heure annoncée est passée : nouvelle heure d'après ce qu'il reste à faire. */
export function nouvelleArrivee(
  t: Temps,
  mode: ModeCommande,
  statut: StatutCommande,
  maintenant: Date,
): Date {
  const pret =
    statut === 'acceptee'
      ? plusTard(
          t.preteVers ?? maintenant,
          plus(maintenant, t.preparationMinutes ?? PREPARATION_PAR_DEFAUT_MINUTES),
        )
      : statut === 'en_preparation'
        ? plusTard(t.preteVers ?? maintenant, plus(maintenant, MARGE_ESTIMATION_MINUTES))
        : maintenant;
  return arrivee(pret, t, mode);
}

/** Heure à partir de laquelle le client peut annuler une commande acceptée mais pas commencée. */
export const annulableLe = (t: Temps): Date | undefined =>
  t.preteVersInitiale && plus(t.preteVersInitiale, RETARD_ANNULATION_MINUTES);

/** Retard d'une livraison par rapport à l'heure promise, et qui l'explique. */
export interface Retard {
  minutes: number;
  restaurantMinutes: number;
  livreurMinutes: number;
}

/**
 * Le livreur ne répond que de son trajet : venir au restaurant une fois le plat prêt
 * (`APPROCHE_MINUTES`), puis aller chez le client. Attendre la cuisine ne lui est jamais compté.
 * Le reste du retard vient du restaurant (préparation, livreur choisi trop tard).
 */
export function mesurerRetard(t: Temps, preteLe: Date | undefined, livreeLe: Date): Retard | null {
  if (!t.promiseLe) return null;
  const minutes = minutesEntre(t.promiseLe, livreeLe);
  if (minutes <= 0) return null;
  let livreur = 0;
  if (t.recupereeLe) {
    const depart = preteLe && t.courseAccepteeLe && plusTard(preteLe, t.courseAccepteeLe);
    if (depart) livreur += Math.max(0, minutesEntre(depart, t.recupereeLe) - APPROCHE_MINUTES);
    const route = trajetDe(t, 'livraison') + MARGE_ESTIMATION_MINUTES;
    livreur += Math.max(0, minutesEntre(t.recupereeLe, livreeLe) - route);
  }
  livreur = Math.min(livreur, minutes);
  return { minutes, restaurantMinutes: minutes - livreur, livreurMinutes: livreur };
}
