import type { HeureLocale, IsoDate } from '@resto/contracts';
import {
  decalerDate,
  estCommence,
  jourSemaine,
  MINUTES_PAR_JOUR,
  versHeure,
  versMinutes,
} from './temps.js';

export interface Plage {
  /** 1 = lundi … 7 = dimanche. */
  jour: number;
  ouverture: HeureLocale;
  fermeture: HeureLocale;
}

/**
 * Débuts de créneaux (minutes depuis le minuit de `jour`) d'une plage horaire.
 * Les créneaux commencent à l'ouverture puis tous les `duree` minutes ; le dernier finit au plus tard à la fermeture.
 * Une plage dont la fermeture est antérieure ou égale à l'ouverture finit le lendemain
 * (fermeture égale à l'ouverture = 24 h) : ses créneaux d'après minuit valent alors 1440 minutes ou plus.
 */
function debutsDePlage(plage: Plage, duree: number): number[] {
  const ouverture = versMinutes(plage.ouverture);
  const fermeture = versMinutes(plage.fermeture);
  if (ouverture === undefined || fermeture === undefined) return [];
  const fin = fermeture <= ouverture ? fermeture + MINUTES_PAR_JOUR : fermeture;
  const debuts: number[] = [];
  for (let debut = ouverture; debut + duree <= fin; debut += duree) debuts.push(debut);
  return debuts;
}

/**
 * Heures de début (`HH:MM`) des créneaux d'une date, triées et sans doublon.
 * Un créneau appartient à la date où il commence : ceux d'une plage de la veille qui franchit minuit
 * comptent pour `date`, ceux d'après minuit d'une plage de `date` comptent pour le lendemain.
 */
export function grilleDuJour(
  date: IsoDate,
  horaires: readonly Plage[],
  duree: number,
): HeureLocale[] {
  if (!Number.isInteger(duree) || duree <= 0) return [];
  const jour = jourSemaine(date);
  const veille = jourSemaine(decalerDate(date, -1));
  const minutes = new Set<number>();
  for (const plage of horaires) {
    if (plage.jour === jour) {
      for (const d of debutsDePlage(plage, duree)) if (d < MINUTES_PAR_JOUR) minutes.add(d);
    }
    if (plage.jour === veille) {
      for (const d of debutsDePlage(plage, duree))
        if (d >= MINUTES_PAR_JOUR) minutes.add(d - MINUTES_PAR_JOUR);
    }
  }
  return [...minutes].sort((a, b) => a - b).map(versHeure);
}

/** Créneaux encore réservables d'une date : ceux qui n'ont pas commencé, avec leurs places restantes. */
export function creneauxDisponibles(params: {
  date: IsoDate;
  horaires: readonly Plage[];
  dureeCreneauMinutes: number;
  placesParCreneau: number;
  /** Personnes déjà placées (réservations `demandee` ou `confirmee`) par heure de début. */
  occupation: ReadonlyMap<HeureLocale, number>;
  maintenant?: Date;
}): { heure: HeureLocale; placesRestantes: number }[] {
  const maintenant = params.maintenant ?? new Date();
  return grilleDuJour(params.date, params.horaires, params.dureeCreneauMinutes)
    .filter((heure) => !estCommence(params.date, versMinutes(heure)!, maintenant))
    .map((heure) => ({
      heure,
      placesRestantes: placesRestantes(params.placesParCreneau, params.occupation.get(heure) ?? 0),
    }));
}

export function placesRestantes(placesParCreneau: number, occupees: number): number {
  return Math.max(0, placesParCreneau - occupees);
}
