import { FUSEAU_HORAIRE } from '@resto/contracts';

/** Décalage (en minutes) du fuseau de Dschang à un instant donné. Africa/Douala : UTC+1, sans heure d'été. */
function decalageMinutes(instant: Date): number {
  const morceaux = new Intl.DateTimeFormat('en-US', {
    timeZone: FUSEAU_HORAIRE,
    hourCycle: 'h23',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
  }).formatToParts(instant);
  const v = (t: string) => Number(morceaux.find((m) => m.type === t)!.value);
  const local = Date.UTC(v('year'), v('month') - 1, v('day'), v('hour'), v('minute'));
  return Math.round((local - instant.getTime()) / 60_000);
}

/** Date du jour à Dschang (`AAAA-MM-JJ`). */
export function jourLocal(instant: Date): string {
  return new Date(instant.getTime() + decalageMinutes(instant) * 60_000).toISOString().slice(0, 10);
}

/** Période du `du` 00:00 au lendemain du `au` 00:00, heure de Dschang, en instants UTC. */
export function bornesPeriodeLocale(du: string, au: string): { debut: Date; fin: Date } {
  const minuit = (jour: string) => {
    const naif = new Date(`${jour}T00:00:00Z`);
    return new Date(naif.getTime() - decalageMinutes(naif) * 60_000);
  };
  const lendemain = new Date(`${au}T00:00:00Z`);
  lendemain.setUTCDate(lendemain.getUTCDate() + 1);
  return { debut: minuit(du), fin: minuit(lendemain.toISOString().slice(0, 10)) };
}

/** Nombre de jours de `du` à `au` inclus. */
export function joursInclus(du: string, au: string): number {
  return (
    Math.round((Date.parse(`${au}T00:00:00Z`) - Date.parse(`${du}T00:00:00Z`)) / 86_400_000) + 1
  );
}
