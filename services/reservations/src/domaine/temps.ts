import { FUSEAU_HORAIRE, type HeureLocale, type IsoDate } from '@resto/contracts';

export const MINUTES_PAR_JOUR = 24 * 60;
const FORMAT_HEURE = /^([01][0-9]|2[0-3]):([0-5][0-9])$/;
const FORMAT_DATE = /^(\d{4})-(\d{2})-(\d{2})$/;

/** `HH:MM` → minutes depuis minuit ; `undefined` si l'heure est mal formée. */
export function versMinutes(heure: HeureLocale): number | undefined {
  const m = FORMAT_HEURE.exec(heure);
  return m ? Number(m[1]) * 60 + Number(m[2]) : undefined;
}

export function versHeure(minutes: number): HeureLocale {
  const h = Math.floor(minutes / 60);
  const m = minutes % 60;
  return `${String(h).padStart(2, '0')}:${String(m).padStart(2, '0')}`;
}

/** Vrai si `date` est une date calendaire valide au format `AAAA-MM-JJ`. */
export function estDateValide(date: string): boolean {
  const m = FORMAT_DATE.exec(date);
  if (!m) return false;
  const d = new Date(Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3])));
  return d.toISOString().slice(0, 10) === date;
}

/** Jour de la semaine d'une date, 1 = lundi … 7 = dimanche (convention du contrat `Horaire`). */
export function jourSemaine(date: IsoDate): number {
  const j = new Date(`${date}T00:00:00Z`).getUTCDay();
  return j === 0 ? 7 : j;
}

export function decalerDate(date: IsoDate, jours: number): IsoDate {
  const d = new Date(`${date}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() + jours);
  return d.toISOString().slice(0, 10);
}

/** Date et heure courantes à Dschang (Africa/Douala). */
export function maintenantLocal(maintenant: Date = new Date()): { date: IsoDate; minutes: number } {
  const parties = Object.fromEntries(
    new Intl.DateTimeFormat('en-CA', {
      timeZone: FUSEAU_HORAIRE,
      year: 'numeric',
      month: '2-digit',
      day: '2-digit',
      hour: '2-digit',
      minute: '2-digit',
      hourCycle: 'h23',
    })
      .formatToParts(maintenant)
      .map((p) => [p.type, p.value]),
  );
  return {
    date: `${parties.year}-${parties.month}-${parties.day}`,
    minutes: Number(parties.hour) * 60 + Number(parties.minute),
  };
}

/** Vrai si le créneau (date, heure locale) a déjà commencé. */
export function estCommence(
  date: IsoDate,
  minutes: number,
  maintenant: Date = new Date(),
): boolean {
  const ici = maintenantLocal(maintenant);
  return date < ici.date || (date === ici.date && minutes <= ici.minutes);
}
