import { FUSEAU_HORAIRE } from '@resto/contracts';

export interface Plage {
  jour: number; // 1 = lundi … 7 = dimanche
  ouverture: string; // HH:MM
  fermeture: string; // HH:MM ; < ouverture : finit le lendemain ; = ouverture : 24 h
}

export interface MomentLocal {
  jour: number;
  minutes: number;
}

const JOURS: Record<string, number> = { Mon: 1, Tue: 2, Wed: 3, Thu: 4, Fri: 5, Sat: 6, Sun: 7 };
const FORMAT = new Intl.DateTimeFormat('en-GB', {
  timeZone: FUSEAU_HORAIRE,
  weekday: 'short',
  hour: '2-digit',
  minute: '2-digit',
  hourCycle: 'h23',
});

/** Jour de la semaine et minute du jour à Dschang (Africa/Douala). */
export function momentLocal(date: Date): MomentLocal {
  const parts = Object.fromEntries(FORMAT.formatToParts(date).map((p) => [p.type, p.value]));
  return {
    jour: JOURS[parts.weekday!]!,
    minutes: Number(parts.hour) * 60 + Number(parts.minute),
  };
}

export const enMinutes = (hhmm: string) => {
  const [h, m] = hhmm.split(':');
  return Number(h) * 60 + Number(m);
};

export const jourPrecedent = (jour: number) => (jour === 1 ? 7 : jour - 1);

export function plageCouvre(p: Plage, t: MomentLocal): boolean {
  const o = enMinutes(p.ouverture);
  const f = enMinutes(p.fermeture);
  if (o < f) return p.jour === t.jour && t.minutes >= o && t.minutes < f;
  // Plage de nuit (ou de 24 h si o = f) : de l'ouverture à minuit le jour J, puis de minuit
  // à la fermeture le lendemain. Même règle que le filtre SQL de RestaurantsService.lister.
  return (
    (p.jour === t.jour && t.minutes >= o) || (p.jour === jourPrecedent(t.jour) && t.minutes < f)
  );
}

export function estOuvert(horaires: readonly Plage[], date: Date): boolean {
  const t = momentLocal(date);
  return horaires.some((p) => plageCouvre(p, t));
}
