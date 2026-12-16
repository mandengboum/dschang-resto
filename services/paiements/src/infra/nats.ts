import { Logger } from '@nestjs/common';
import { connect, type NatsConnection } from '@nats-io/transport-node';
import { jetstream, jetstreamManager } from '@nats-io/jetstream';
import {
  DELAI_REQUETE_MS,
  estErreurInterne,
  FLUX,
  sujetsDuFlux,
  type Evenement,
  type ReponseInterne,
  type Uuid,
} from '@resto/contracts';
import { CommandesIndisponible, type ReponseMontant, type SourceCommandes } from '../ports.js';

const logger = new Logger('NATS');

export async function connecterNats(url: string): Promise<NatsConnection> {
  return connect({ servers: url, name: 'paiements', maxReconnectAttempts: -1 });
}

/** Crée le flux PAIEMENTS s'il n'existe pas, avec ses sujets exacts (jamais de joker). */
export async function declarerFlux(nc: NatsConnection) {
  const jsm = await jetstreamManager(nc);
  const sujets = sujetsDuFlux(FLUX.PAIEMENTS);
  try {
    const info = await jsm.streams.info(FLUX.PAIEMENTS);
    const manquants = sujets.filter((s) => !info.config.subjects?.includes(s));
    if (manquants.length) {
      await jsm.streams.update(FLUX.PAIEMENTS, { ...info.config, subjects: sujets });
    }
  } catch {
    await jsm.streams.add({ name: FLUX.PAIEMENTS, subjects: sujets });
    logger.log(`Flux ${FLUX.PAIEMENTS} créé (${sujets.join(', ')})`);
  }
}

/** Publication JetStream ; l'`id` de l'enveloppe sert de `Nats-Msg-Id`. */
export function publieur(nc: NatsConnection) {
  const js = jetstream(nc);
  return async (e: Evenement) => {
    await js.publish(e.sujet, JSON.stringify(e), { msgID: e.id });
  };
}

export class SourceCommandesNats implements SourceCommandes {
  constructor(private readonly nc: NatsConnection) {}

  async montant(commandeId: Uuid, clientId: Uuid): Promise<ReponseMontant> {
    let r: ReponseInterne<'commandes.commande.montant'>;
    try {
      const msg = await this.nc.request(
        'commandes.commande.montant',
        JSON.stringify({ commandeId, clientId }),
        { timeout: DELAI_REQUETE_MS },
      );
      r = msg.json();
    } catch (e) {
      logger.warn(`commandes.commande.montant : ${(e as Error).message}`);
      throw new CommandesIndisponible();
    }
    if (estErreurInterne(r)) {
      if (r.erreur.code === 'COMMANDE_INTROUVABLE') return 'introuvable';
      throw new Error(`commandes.commande.montant : ${r.erreur.code}`);
    }
    return r;
  }
}
