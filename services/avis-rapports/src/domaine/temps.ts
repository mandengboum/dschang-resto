/** Dschang (Africa/Douala) est à UTC+1 toute l'année, sans heure d'été. */
export const DECALAGE_DSCHANG = '+01:00';
const JOUR_MS = 24 * 60 * 60 * 1000;
const DECALAGE_MS = 60 * 60 * 1000;

/** Instant UTC du début (minuit, heure de Dschang) d'une journée locale `AAAA-MM-JJ`. */
export function debutJourLocal(date: string): Date {
  return new Date(`${date}T00:00:00${DECALAGE_DSCHANG}`);
}

/** Bornes UTC [début, fin) d'une période locale inclusive `du`…`au`. */
export function bornesPeriode(du: string, au: string): { debut: Date; fin: Date } {
  return { debut: debutJourLocal(du), fin: new Date(debutJourLocal(au).getTime() + JOUR_MS) };
}

/** Journée locale de Dschang (`AAAA-MM-JJ`) d'un instant. */
export function dateLocale(instant: Date): string {
  return new Date(instant.getTime() + DECALAGE_MS).toISOString().slice(0, 10);
}

/** Nombre de jours d'une période inclusive (du = au : 1 jour). */
export function nombreDeJours(du: string, au: string): number {
  return Math.round((Date.parse(`${au}T00:00:00Z`) - Date.parse(`${du}T00:00:00Z`)) / JOUR_MS) + 1;
}

/** Toutes les journées de la période, dans l'ordre. */
export function joursDeLaPeriode(du: string, au: string): string[] {
  const n = nombreDeJours(du, au);
  const depart = Date.parse(`${du}T00:00:00Z`);
  return Array.from({ length: Math.max(0, n) }, (_, i) =>
    new Date(depart + i * JOUR_MS).toISOString().slice(0, 10),
  );
}
