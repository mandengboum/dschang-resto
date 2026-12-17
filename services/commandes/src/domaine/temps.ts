/** Dschang (Africa/Douala) est à UTC+1 toute l'année, sans heure d'été. */
const DECALAGE_DSCHANG = '+01:00';

/** Bornes UTC [début, fin) d'une journée locale de Dschang `AAAA-MM-JJ`. */
export function bornesJourLocal(date: string): { debut: Date; fin: Date } {
  const debut = new Date(`${date}T00:00:00${DECALAGE_DSCHANG}`);
  const fin = new Date(debut.getTime() + 24 * 60 * 60 * 1000);
  return { debut, fin };
}
