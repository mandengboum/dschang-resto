import {
  MongoServerError,
  ObjectId,
  type AggregateOptions,
  type ClientSession,
  type Collection as CollectionMongo,
  type CountDocumentsOptions,
  type Db,
  type DeleteOptions,
  type Document,
  type Filter,
  type FindOneAndUpdateOptions,
  type FindOptions,
  type OptionalUnlessRequiredId,
  type UpdateFilter,
  type UpdateOptions,
  type WithId,
} from 'mongodb';

type Maj<T extends Document> = UpdateFilter<T> | Document[];

/**
 * Une collection, vue d'une transaction ou hors transaction. La session est ajoutée à chaque appel :
 * une lecture ou une écriture ne peut pas sortir par oubli de la transaction en cours.
 *
 * Dans une transaction, faire les appels l'un après l'autre (pas de `Promise.all`).
 */
export class Col<T extends Document & { _id: unknown }> {
  constructor(
    private readonly brute: CollectionMongo<T>,
    private readonly session?: ClientSession,
  ) {}

  private avec<O extends object>(options?: O): O & { session?: ClientSession } {
    return { ...(options as O), ...(this.session ? { session: this.session } : {}) };
  }

  trouver(filtre: Filter<T>, options?: FindOptions): Promise<WithId<T>[]> {
    return this.brute.find(filtre, this.avec(options)).toArray();
  }

  un(filtre: Filter<T>, options?: FindOptions): Promise<WithId<T> | null> {
    return this.brute.findOne(filtre, this.avec(options));
  }

  compter(filtre: Filter<T>, options?: CountDocumentsOptions): Promise<number> {
    return this.brute.countDocuments(filtre, this.avec(options));
  }

  agreger<R extends Document>(etapes: Document[], options?: AggregateOptions): Promise<R[]> {
    return this.brute.aggregate<R>(etapes, this.avec(options)).toArray();
  }

  async inserer(document: T): Promise<void> {
    await this.brute.insertOne(document as OptionalUnlessRequiredId<T>, this.avec());
  }

  async insererTous(documents: T[]): Promise<void> {
    if (documents.length === 0) return;
    await this.brute.insertMany(documents as OptionalUnlessRequiredId<T>[], this.avec());
  }

  /**
   * Insère sauf si un document répond déjà au filtre (par défaut : même `_id`). Renvoie `true` si inséré.
   * À préférer à une insertion suivie d'un rattrapage : un doublon annule toute la transaction.
   */
  async insererSiAbsent(document: T, filtre?: Filter<T>): Promise<boolean> {
    const f = filtre ?? ({ _id: document._id } as Filter<T>);
    // MongoDB pose lui-même les champs comparés à une valeur simple et refuse de les écrire deux fois.
    const poses = Object.entries(f)
      .filter(([, v]) => typeof v === 'string' || typeof v === 'number')
      .map(([cle]) => cle);
    const reste = Object.fromEntries(
      Object.entries(document).filter(([cle]) => !poses.includes(cle)),
    );
    const r = await this.brute.updateOne(
      f,
      { $setOnInsert: reste } as unknown as UpdateFilter<T>,
      this.avec({ upsert: true }),
    );
    return r.upsertedCount === 1;
  }

  /** Renvoie le nombre de documents trouvés (modifiés ou déjà à jour). */
  async modifier(filtre: Filter<T>, maj: Maj<T>, options?: UpdateOptions): Promise<number> {
    const r = await this.brute.updateOne(filtre, maj, this.avec(options));
    return r.matchedCount + r.upsertedCount;
  }

  async modifierTous(filtre: Filter<T>, maj: Maj<T>, options?: UpdateOptions): Promise<number> {
    return (await this.brute.updateMany(filtre, maj, this.avec(options))).matchedCount;
  }

  /** Modifie un document et le renvoie à jour ; `null` si aucun ne répond au filtre. */
  modifierEtLire(
    filtre: Filter<T>,
    maj: Maj<T>,
    options?: FindOneAndUpdateOptions,
  ): Promise<WithId<T> | null> {
    return this.brute.findOneAndUpdate(filtre, maj, {
      returnDocument: 'after',
      ...this.avec(options),
      includeResultMetadata: false,
    });
  }

  async effacer(filtre: Filter<T>, options?: DeleteOptions): Promise<number> {
    return (await this.brute.deleteOne(filtre, this.avec(options))).deletedCount;
  }

  async effacerTous(filtre: Filter<T>, options?: DeleteOptions): Promise<number> {
    return (await this.brute.deleteMany(filtre, this.avec(options))).deletedCount;
  }

  /**
   * Lit un document et le réserve jusqu'à la fin de la transaction (l'équivalent d'un `SELECT … FOR UPDATE`) :
   * deux transactions qui verrouillent le même document passent l'une après l'autre, la seconde étant rejouée.
   */
  verrouiller(filtre: Filter<T>): Promise<WithId<T> | null> {
    if (!this.session) throw new Error('verrouiller() ne sert que dans une transaction');
    return this.modifierEtLire(filtre, {
      $set: { verrou: new ObjectId() },
    } as unknown as UpdateFilter<T>);
  }
}

/** Accès aux collections du service, hors transaction (`base.acces`) ou dans une transaction. */
export class Acces {
  /** Vrai si un événement a été ajouté à l'outbox par cet accès. */
  evenementAjoute = false;

  constructor(
    private readonly db: Db,
    private readonly session?: ClientSession,
  ) {}

  col<T extends Document & { _id: unknown }>(nom: string): Col<T> {
    return new Col<T>(this.db.collection<T>(nom), this.session);
  }

  /** Verrou nommé, tenu jusqu'à la fin de la transaction, même si rien d'autre n'existe encore à verrouiller. */
  async verrou(nom: string): Promise<void> {
    if (!this.session) throw new Error('verrou() ne sert que dans une transaction');
    await this.col<{ _id: string; verrou?: ObjectId }>('verrous').modifier(
      { _id: nom },
      { $set: { verrou: new ObjectId() } },
      { upsert: true },
    );
  }
}

/** Champs de l'index unique violé (`{ email: 1 }` donne `['email']`), ou `null` pour une autre erreur. */
export function champsEnDouble(e: unknown): string[] | null {
  if (!(e instanceof MongoServerError) || e.code !== 11000) return null;
  return Object.keys((e.keyPattern as Record<string, unknown> | undefined) ?? {});
}

/** Texte saisi à chercher tel quel, sans que ses caractères spéciaux ne deviennent une expression régulière. */
export const echapperRegex = (s: string) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

/** Objet tel qu'il partirait en JSON : un champ `undefined` disparaît, au lieu de devenir `null` en base. */
export const enJson = <T>(v: T): T => JSON.parse(JSON.stringify(v)) as T;
