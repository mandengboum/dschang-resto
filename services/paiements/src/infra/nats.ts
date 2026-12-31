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
  type SujetEvenement,
  type Uuid,
} from '@resto/contracts';
import { STATUTS_COMMANDE_NON_PAYABLES } from '../domaine/modele.js';
import type { CompteLivreur, SourceComptesLivreurs } from '../versements.service.js';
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
  return ecouter<'commandes.commande.statut_change'>(
    nc,
    FLUX.COMMANDES,
    'commandes.commande.statut_change',
    durable,
    async (e) => {
      if (STATUTS_COMMANDE_NON_PAYABLES.includes(e.donnees.nouveau))
        await surClose(e.donnees.commandeId);
    },
  );
}

/** Consommateur durable d'un sujet ; un message dont le traitement échoue est renvoyé plus tard. */
async function ecouter<S extends SujetEvenement>(
  nc: NatsConnection,
  flux: (typeof FLUX)[keyof typeof FLUX],
  sujet: S,
  durable: string,
  traiter: (e: Evenement<S>) => Promise<void>,
) {
  const jsm = await jetstreamManager(nc);
  await jsm.streams.info(flux);
  try {
    await jsm.consumers.info(flux, durable);
  } catch {
    await jsm.consumers.add(flux, {
      durable_name: durable,
      ack_policy: AckPolicy.Explicit,
      deliver_policy: DeliverPolicy.All,
      filter_subjects: [sujet],
    });
  }
  const messages = await (await jetstream(nc).consumers.get(flux, durable)).consume();
  void (async () => {
    for await (const m of messages) {
      let e: Evenement<S>;
      try {
        e = m.json();
      } catch {
        m.term();
        continue;
      }
      try {
        await traiter(e);
        m.ack();
      } catch (err) {
        logger.warn(`${m.subject} : ${(err as Error).message} ; renvoi plus tard`);
        m.nak(5_000);
      }
    }
  })();
  return messages;
}

/**
 * Écoute les réclamations tranchées par l'admin et appelle `surRemboursement` quand il a décidé de
 * rembourser. Même principe que `ecouterCommandesCloses`.
 */
export async function ecouterReclamations(
  nc: NatsConnection,
  surRemboursement: (commandeId: Uuid) => Promise<void>,
  durable = 'paiements-reclamations',
) {
  return ecouter<'livraisons.reclamation.tranchee'>(
    nc,
    FLUX.LIVRAISONS,
    'livraisons.reclamation.tranchee',
    durable,
    async (e) => {
      if (e.donnees.rembourser) await surRemboursement(e.donnees.commandeId);
    },
  );
}

/** Écoute les gains à verser aux livreurs. Même principe que `ecouterCommandesCloses`. */
export async function ecouterGains(
  nc: NatsConnection,
  surGain: (d: Evenement<'livraisons.gain.a_verser'>['donnees']) => Promise<void>,
  durable = 'paiements-gains',
) {
  return ecouter<'livraisons.gain.a_verser'>(
    nc,
    FLUX.LIVRAISONS,
    'livraisons.gain.a_verser',
    durable,
    (e) => surGain(e.donnees),
  );
}

/** Écoute les primes de ponctualité à verser aux livreurs. */
export async function ecouterPrimes(
  nc: NatsConnection,
  surPrime: (d: Evenement<'livraisons.prime.a_verser'>['donnees']) => Promise<void>,
  durable = 'paiements-primes',
) {
  return ecouter<'livraisons.prime.a_verser'>(
    nc,
    FLUX.LIVRAISONS,
    'livraisons.prime.a_verser',
    durable,
    (e) => surPrime(e.donnees),
  );
}

export class SourceComptesLivreursNats implements SourceComptesLivreurs {
  constructor(private readonly nc: NatsConnection) {}

  async compte(livreurId: Uuid): Promise<CompteLivreur | null> {
    const sujet = 'livraisons.livreur.compte';
    const msg = await this.nc.request(sujet, JSON.stringify({ livreurId }), {
      timeout: DELAI_REQUETE_MS,
    });
    const r: ReponseInterne<typeof sujet> = msg.json();
    if (!estErreurInterne(r)) return r.mobileMoney ?? null;
    if (r.erreur.code === 'LIVREUR_INTROUVABLE') return null;
    throw new Error(`${sujet} : ${r.erreur.code}`);
  }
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
