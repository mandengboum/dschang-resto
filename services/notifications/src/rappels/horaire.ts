/** Dschang (Africa/Douala) est à UTC+1 toute l'année, sans heure d'été. */
const DECALAGE_DSCHANG = '+01:00';
export const AVANCE_RAPPEL_MS = 2 * 60 * 60 * 1000;

/** Début du créneau (date AAAA-MM-JJ et heure HH:MM locales) en instant absolu. */
export function debutCreneau(date: string, heure: string): Date {
  return new Date(`${date}T${heure.slice(0, 5)}:00${DECALAGE_DSCHANG}`);
}

/** Heure d'envoi du rappel : 2 h avant le créneau. */
export function heureRappel(creneau: Date): Date {
  return new Date(creneau.getTime() - AVANCE_RAPPEL_MS);
}
