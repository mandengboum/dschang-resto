export interface Horloge {
  maintenant(): Date;
}
export const HORLOGE = Symbol('HORLOGE');
export const horlogeSysteme: Horloge = { maintenant: () => new Date() };
