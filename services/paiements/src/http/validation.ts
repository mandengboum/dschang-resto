import { FORMAT_TELEPHONE } from '../domaine/telephone.js';
import { ErreurMetier } from '../erreurs.js';
import type { SaisiePaiement } from '../paiements.service.js';

export const FORMAT_UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export function lireSaisie(corps: unknown): SaisiePaiement {
  const o = (typeof corps === 'object' && corps !== null ? corps : {}) as Record<string, unknown>;
  const champs: string[] = [];
  if (typeof o.commandeId !== 'string' || !FORMAT_UUID.test(o.commandeId))
    champs.push('commandeId');
  if (o.operateur !== 'mtn' && o.operateur !== 'orange') champs.push('operateur');
  if (typeof o.telephone !== 'string' || !FORMAT_TELEPHONE.test(o.telephone))
    champs.push('telephone');
  if (champs.length) throw new ErreurMetier('VALIDATION', { champs });
  return {
    commandeId: (o.commandeId as string).toLowerCase(),
    operateur: o.operateur as SaisiePaiement['operateur'],
    telephone: o.telephone as string,
  };
}
