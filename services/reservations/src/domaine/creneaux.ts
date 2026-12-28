import type { HeureLocale, IsoDate, TrancheReservation, TypeTable } from '@resto/contracts';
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

export interface Tranche {
  heure: HeureLocale;
  fin: HeureLocale;
}

export interface ConfigCreneaux {
  horaires: readonly Plage[];
  dureeCreneauMinutes: number;
  /** Tranches fixées par le restaurant ; vide = grille calculée depuis les horaires. */
  tranches: readonly TrancheReservation[];
}

/** Tranches réservables d'une date, triées : celles du restaurant, sinon la grille des horaires. */
export function tranchesDuJour(date: IsoDate, config: ConfigCreneaux): Tranche[] {
  if (config.tranches.length) {
    const jour = jourSemaine(date);
    return config.tranches
      .filter((t) => t.jours.includes(jour))
      .map((t) => ({ heure: t.debut, fin: t.fin }))
      .sort((a, b) => a.heure.localeCompare(b.heure));
  }
  return grilleDuJour(date, config.horaires, config.dureeCreneauMinutes).map((heure) => ({
    heure,
    fin: versHeure((versMinutes(heure)! + config.dureeCreneauMinutes) % MINUTES_PAR_JOUR),
  }));
}

export interface CreneauDisponible extends Tranche {
  /** Places du type de table qui en a le plus : une réservation tient dans un seul type. */
  placesRestantes: number;
  typesTable: (TypeTable & { placesRestantes: number })[];
}

/** Clé d'occupation : heure de début et type de table. */
export const cleOccupation = (heure: HeureLocale, typeTableId: string) => `${heure} ${typeTableId}`;

/** Créneaux encore réservables d'une date : ceux qui n'ont pas commencé, avec leurs places restantes. */
export function creneauxDisponibles(params: {
  date: IsoDate;
  config: ConfigCreneaux & { typesTable: readonly TypeTable[] };
  /** Personnes déjà placées (réservations `demandee` ou `confirmee`), par `cleOccupation`. */
  occupation: ReadonlyMap<string, number>;
  maintenant?: Date;
}): CreneauDisponible[] {
  const maintenant = params.maintenant ?? new Date();
  return tranchesDuJour(params.date, params.config)
    .filter((t) => !estCommence(params.date, versMinutes(t.heure)!, maintenant))
    .map((t) => {
      const typesTable = params.config.typesTable.map((type) => ({
        ...type,
        placesRestantes: placesRestantes(
          type.places,
          params.occupation.get(cleOccupation(t.heure, type.id)) ?? 0,
        ),
      }));
      return {
        ...t,
        placesRestantes: Math.max(0, ...typesTable.map((x) => x.placesRestantes)),
        typesTable,
      };
    });
}

export function placesRestantes(places: number, occupees: number): number {
  return Math.max(0, places - occupees);
}
