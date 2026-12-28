import { FORMAT_TELEPHONE } from '../domaine/telephone.js';
import { ErreurMetier } from '../erreurs.js';
import type { SaisiePaiement } from '../paiements.service.js';

export const FORMAT_UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export function lireSaisie(corps: unknown): SaisiePaiement {
  const o = (typeof corps === 'object' && corps !== null ? corps : {}) as Record<string, unknown>;
  const champs: string[] = [];
  // Exactement un des deux : une commande ou une réservation.
  const objet = o.reservationId !== undefined ? 'reservation' : 'commande';
  const cible = objet === 'reservation' ? o.reservationId : o.commandeId;
  if (typeof cible !== 'string' || !FORMAT_UUID.test(cible)) champs.push(`${objet}Id`);
  else if (o.reservationId !== undefined && o.commandeId !== undefined) champs.push('commandeId');
  if (o.operateur !== 'mtn' && o.operateur !== 'orange') champs.push('operateur');
  if (typeof o.telephone !== 'string' || !FORMAT_TELEPHONE.test(o.telephone))
    champs.push('telephone');
  if (champs.length) throw new ErreurMetier('VALIDATION', { champs });
  return {
    ...(objet === 'reservation' ? { objet } : {}),
    commandeId: (cible as string).toLowerCase(),
    operateur: o.operateur as SaisiePaiement['operateur'],
    telephone: o.telephone as string,
  };
}
