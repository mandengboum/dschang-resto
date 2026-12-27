import { Logger } from '@nestjs/common';
import { connect, type NatsConnection } from '@nats-io/transport-node';
import { AckPolicy, DeliverPolicy, jetstream, jetstreamManager } from '@nats-io/jetstream';
import {
  DELAI_REQUETE_MS,
  estErreurInterne,
  FLUX,
  sujetsDuFlux,
  type Evenement,
  type ReponseInterne,
  type Uuid,
} from '@resto/contracts';
import { STATUTS_COMMANDE_NON_PAYABLES } from '../domaine/modele.js';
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

/**
 * Écoute les commandes refusées ou annulées (consommateur durable sur le flux de Commandes) et
 * appelle `surClose`. Lève une erreur tant que le flux n'existe pas : l'appelant réessaie.
 */
export async function ecouterCommandesCloses(
  nc: NatsConnection,
  surClose: (commandeId: Uuid) => Promise<void>,
  durable = 'paiements-commandes',
) {
  const jsm = await jetstreamManager(nc);
  await jsm.streams.info(FLUX.COMMANDES);
  try {
    await jsm.consumers.info(FLUX.COMMANDES, durable);
  } catch {
    await jsm.consumers.add(FLUX.COMMANDES, {
      durable_name: durable,
      ack_policy: AckPolicy.Explicit,
      deliver_policy: DeliverPolicy.All,
      filter_subjects: ['commandes.commande.statut_change'],
    });
  }
  const messages = await (await jetstream(nc).consumers.get(FLUX.COMMANDES, durable)).consume();
  void (async () => {
    for await (const m of messages) {
      let e: Evenement<'commandes.commande.statut_change'>;
      try {
        e = m.json();
      } catch {
        m.term();
        continue;
      }
      try {
        if (STATUTS_COMMANDE_NON_PAYABLES.includes(e.donnees.nouveau))
          await surClose(e.donnees.commandeId);
        m.ack();
      } catch (err) {
        logger.warn(`${m.subject} : ${(err as Error).message} ; renvoi plus tard`);
        m.nak(5_000);
      }
    }
  })();
  return messages;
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
