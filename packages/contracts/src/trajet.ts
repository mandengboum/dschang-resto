/** Temps d'une commande : trajet, fourchette annoncée au client et retards. */

export interface PositionGps {
  lat: number;
  lng: number;
}

/** Distance à vol d'oiseau, en mètres (haversine). */
export function distanceMetres(a: PositionGps, b: PositionGps): number {
  const rad = (d: number) => (d * Math.PI) / 180;
  const h =
    Math.sin(rad(b.lat - a.lat) / 2) ** 2 +
    Math.cos(rad(a.lat)) * Math.cos(rad(b.lat)) * Math.sin(rad(b.lng - a.lng) / 2) ** 2;
  return Math.round(2 * 6_371_000 * Math.asin(Math.sqrt(h)));
}

/** Trajet retenu quand le restaurant ou le client n'est pas placé sur la carte. */
export const TRAJET_PAR_DEFAUT_MINUTES = 15;
/** Une route est plus longue que la ligne droite : +40 % en ville. */
const DETOUR_ROUTE = 1.4;
const VITESSE_KMH = 20;
/** Démarrer, trouver la porte. */
const MANOEUVRE_MINUTES = 3;

/**
 * Durée estimée d'un trajet en ville, en minutes. Seul endroit du serveur où elle est calculée : un
 * service de cartes (ex. Google Maps) se brancherait ici. L'app a la même formule (`etat/estimation.dart`).
 */
export function minutesTrajet(de?: PositionGps | null, vers?: PositionGps | null): number {
  if (!de || !vers) return TRAJET_PAR_DEFAUT_MINUTES;
  const km = (distanceMetres(de, vers) * DETOUR_ROUTE) / 1000;
  return Math.min(90, Math.ceil((km / VITESSE_KMH) * 60) + MANOEUVRE_MINUTES);
}

/** Délai de préparation si le restaurant n'en a pas indiqué. */
export const PREPARATION_PAR_DEFAUT_MINUTES = 20;
/** Largeur de la fourchette annoncée (« 35 à 45 min ») : l'heure promise en est la fin. */
export const MARGE_ESTIMATION_MINUTES = 10;
/**
 * Le restaurant a accepté mais n'a rien commencé : ce délai après l'heure où le plat devait être prêt,
 * le client peut annuler et être remboursé. Du temps ajouté par le restaurant ne repousse pas ce droit.
 */
export const RETARD_ANNULATION_MINUTES = 20;
