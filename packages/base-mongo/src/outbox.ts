import type { ChargesUtiles, Evenement, SujetEvenement } from '@resto/contracts';
import { ObjectId } from 'mongodb';
import { randomUUID } from 'node:crypto';
import { champsEnDouble, enJson, type Acces } from './acces.js';
import type { BaseMongo } from './base.js';

export interface DocOutbox {
  _id: string;
  sujet: string;
  enveloppe: Evenement;
  cree_le: Date;
  /** Départage deux événements écrits dans la même milliseconde, dans l'ordre d'écriture. */
  ordre: ObjectId;
  publie_le: Date | null;
}

export interface DocEvenementTraite {
  _id: string;
  sujet: string;
  traite_le: Date;
}

/** Écrit dans l'outbox une enveloppe déjà formée, dans la transaction de la donnée qu'elle décrit. */
export async function ajouterEnveloppe(tx: Acces, enveloppe: Evenement): Promise<void> {
  await tx.col<DocOutbox>('outbox').inserer({
    _id: enveloppe.id,
    sujet: enveloppe.sujet,
    enveloppe: enJson(enveloppe),
    cree_le: new Date(),
    ordre: new ObjectId(),
    publie_le: null,
  });
  tx.evenementAjoute = true;
}

/** Écrit un événement dans l'outbox, dans la transaction de la donnée qu'il décrit. */
export async function ajouterEvenement<S extends SujetEvenement>(
  tx: Acces,
  sujet: S,
  donnees: ChargesUtiles[S],
  correlationId?: string,
): Promise<void> {
  const enveloppe: Evenement<S> = {
    id: randomUUID(),
    sujet,
    version: 1,
    produitLe: new Date().toISOString(),
    ...(correlationId ? { correlationId } : {}),
    donnees,
  };
  await ajouterEnveloppe(tx, enveloppe as Evenement);
}

/** Marque un événement reçu comme traité. Renvoie `false` s'il l'était déjà (doublon à ignorer). */
export function marquerTraite(tx: Acces, id: string, sujet: string): Promise<boolean> {
  return tx
    .col<DocEvenementTraite>('evenements_traites')
    .insererSiAbsent({ _id: id, sujet, traite_le: new Date() });
}

const BAIL_MS = 60_000;

/**
 * Publie, dans l'ordre d'écriture, les événements en attente. S'arrête au premier échec, signalé à `echec` :
 * l'événement reste en attente et sera repris. Une seule instance du service publie à la fois.
 */
export async function viderOutbox(
  base: BaseMongo,
  publier: (e: Evenement) => Promise<void>,
  echec: (e: Evenement, erreur: Error) => void,
  lot = 100,
): Promise<number> {
  const outbox = base.acces.col<DocOutbox>('outbox');
  const enAttente = () =>
    outbox.trouver({ publie_le: null }, { sort: { cree_le: 1, ordre: 1 }, limit: lot });
  // Le plus souvent il n'y a rien à publier : une seule lecture, sans prendre le bail.
  if (!(await outbox.un({ publie_le: null }, { projection: { _id: 1 } }))) return 0;

  const verrous = base.acces.col<{ _id: string; jusqua?: Date; jeton?: ObjectId }>('verrous');
  const jeton = new ObjectId();
  const debut = Date.now();
  try {
    await verrous.modifier(
      {
        _id: 'outbox',
        $or: [{ jusqua: { $lt: new Date(debut) } }, { jusqua: { $exists: false } }],
      },
      { $set: { jusqua: new Date(debut + BAIL_MS), jeton } },
      { upsert: true },
    );
  } catch (e) {
    if (champsEnDouble(e)) return 0; // Une autre instance publie déjà.
    throw e;
  }
  try {
    let publies = 0;
    // Relu une fois le bail pris : une autre instance a pu publier entre-temps.
    for (const ligne of await enAttente()) {
      if (Date.now() - debut > BAIL_MS / 2) break;
      try {
        await publier(ligne.enveloppe);
      } catch (e) {
        echec(ligne.enveloppe, e as Error);
        break;
      }
      await outbox.modifier({ _id: ligne._id }, { $set: { publie_le: new Date() } });
      publies++;
    }
    return publies;
  } finally {
    await verrous
      .modifier({ _id: 'outbox', jeton }, { $set: { jusqua: new Date(0) } })
      .catch(() => undefined);
  }
}

/** Intervalle de relecture de l'outbox (filet de sécurité : une transaction réveille déjà le relais). */
const intervalleOutbox = () => Number(process.env.OUTBOX_INTERVALLE_MS ?? 2000);

/** Fait tourner `vider` après chaque transaction qui ajoute un événement, et à intervalle régulier. */
export class ReveilOutbox {
  private minuterie?: NodeJS.Timeout;
  private oublier?: () => void;
  private enCours?: Promise<number>;
  private encore = false;

  constructor(
    private readonly base: BaseMongo,
    private readonly publier: (e: Evenement) => Promise<void>,
    private readonly echec: (e: Evenement, erreur: Error) => void,
    private readonly erreur: (e: Error) => void = () => undefined,
  ) {}

  /** `OUTBOX_INTERVALLE_MS=0` : rien n'est publié sans appel à `vider()` (tests). */
  demarrer(intervalle = intervalleOutbox()): void {
    if (intervalle <= 0) return;
    const reveiller = () => void this.vider().catch(this.erreur);
    this.minuterie = setInterval(reveiller, intervalle);
    this.minuterie.unref();
    this.oublier = this.base.surEvenement(reveiller);
  }

  /** N'accepte plus de réveil et attend la fin de la publication en cours. */
  async arreter(): Promise<void> {
    clearInterval(this.minuterie);
    this.minuterie = undefined;
    this.oublier?.();
    this.encore = false;
    await this.enCours?.catch(() => undefined);
  }

  /** Publie ce qui attend ; renvoie le nombre publiés, 0 si une publication est déjà en cours. */
  async vider(lot = 100): Promise<number> {
    if (this.enCours) {
      this.encore = true; // Un événement vient peut-être d'arriver après la lecture en cours.
      return 0;
    }
    try {
      this.enCours = viderOutbox(this.base, this.publier, this.echec, lot);
      const publies = await this.enCours;
      if (publies === lot) this.encore = true; // Lot plein : il en reste sans doute.
      return publies;
    } finally {
      this.enCours = undefined;
      if (this.encore) {
        this.encore = false;
        if (this.minuterie) void this.vider().catch(this.erreur);
      }
    }
  }
}
