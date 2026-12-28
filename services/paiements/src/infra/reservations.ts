import { Logger } from '@nestjs/common';
import type { NatsConnection } from '@nats-io/transport-node';
import { AckPolicy, DeliverPolicy, jetstream, jetstreamManager } from '@nats-io/jetstream';
import {
  DELAI_REQUETE_MS,
  estErreurInterne,
  FLUX,
  type Evenement,
  type ReponseInterne,
  type Uuid,
} from '@resto/contracts';
import { CommandesIndisponible, type SourceReservations } from '../ports.js';

const logger = new Logger('NATS');

export class SourceReservationsNats implements SourceReservations {
  constructor(private readonly nc: NatsConnection) {}

  async montant(reservationId: Uuid, clientId: Uuid) {
    const sujet = 'reservations.reservation.montant';
    let r: ReponseInterne<typeof sujet>;
    try {
      const msg = await this.nc.request(sujet, JSON.stringify({ reservationId, clientId }), {
        timeout: DELAI_REQUETE_MS,
      });
      r = msg.json();
    } catch (e) {
      logger.warn(`${sujet} : ${(e as Error).message}`);
      throw new CommandesIndisponible();
    }
    if (!estErreurInterne(r)) return r;
    if (r.erreur.code === 'RESERVATION_INTROUVABLE') return 'introuvable' as const;
    throw new Error(`${sujet} : ${r.erreur.code}`);
  }
}

/**
 * Écoute les réservations à rembourser (consommateur durable sur le flux de Réservations) et appelle
 * `rembourser`. Lève une erreur tant que le flux n'existe pas : l'appelant réessaie.
 */
export async function ecouterReservationsARembourser(
  nc: NatsConnection,
  rembourser: (reservationId: Uuid) => Promise<void>,
  durable = 'paiements-reservations',
) {
  const jsm = await jetstreamManager(nc);
  await jsm.streams.info(FLUX.RESERVATIONS);
  try {
    await jsm.consumers.info(FLUX.RESERVATIONS, durable);
  } catch {
    await jsm.consumers.add(FLUX.RESERVATIONS, {
      durable_name: durable,
      ack_policy: AckPolicy.Explicit,
      deliver_policy: DeliverPolicy.All,
      filter_subjects: ['reservations.reservation.a_rembourser'],
    });
  }
  const messages = await (await jetstream(nc).consumers.get(FLUX.RESERVATIONS, durable)).consume();
  void (async () => {
    for await (const m of messages) {
      let e: Evenement<'reservations.reservation.a_rembourser'>;
      try {
        e = m.json();
      } catch {
        m.term();
        continue;
      }
      try {
        await rembourser(e.donnees.reservationId);
        m.ack();
      } catch (err) {
        logger.warn(`${m.subject} : ${(err as Error).message} ; renvoi plus tard`);
        m.nak(5_000);
      }
    }
  })();
  return messages;
}
