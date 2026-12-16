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

/**
 * Crée le flux PAIEMENTS s'il n'existe pas, avec ses sujets exacts (jamais de joker).
 * Appelé au démarrage, avant d'accepter des requêtes : Commandes s'y abonne dès son propre démarrage.
 */
export async function declarerFlux(
  nc: NatsConnection,
  nom: string = FLUX.PAIEMENTS,
  sujets: string[] = sujetsDuFlux(FLUX.PAIEMENTS),
): Promise<'cree' | 'mis_a_jour' | 'inchange'> {
  const jsm = await jetstreamManager(nc);
  let config;
  try {
    config = (await jsm.streams.info(nom)).config;
  } catch {
    await jsm.streams.add({ name: nom, subjects: sujets });
    logger.log(`Flux ${nom} créé (${sujets.join(', ')})`);
    return 'cree';
  }
  const actuels = config.subjects ?? [];
  if (actuels.length === sujets.length && sujets.every((s) => actuels.includes(s)))
    return 'inchange';
  await jsm.streams.update(nom, { ...config, subjects: sujets });
  logger.log(`Flux ${nom} mis à jour (${sujets.join(', ')})`);
  return 'mis_a_jour';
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
