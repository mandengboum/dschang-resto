import {
  MongoClient,
  MongoServerError,
  type Db,
  type Document,
  type MongoClientOptions,
} from 'mongodb';
import { isDeepStrictEqual } from 'node:util';
import { Acces } from './acces.js';
import { COLLECTIONS_COMMUNES, validateur, type Collection } from './schema.js';

/** MongoDB de Docker Compose. Les transactions demandent un « replica set », même d'un seul serveur. */
export const URL_MONGO_PAR_DEFAUT = 'mongodb://localhost:27017/?directConnection=true';

export const urlMongo = () => process.env.MONGODB_URL?.trim() || URL_MONGO_PAR_DEFAUT;

const DEJA_CREEE = 48; // NamespaceExists : une autre instance l'a créée entre-temps.

/** Base MongoDB d'un service : connexion, transactions, création des collections. */
export class BaseMongo {
  readonly client: MongoClient;
  readonly db: Db;
  /** Accès hors transaction. */
  readonly acces: Acces;
  private readonly ecouteurs = new Set<() => void>();

  constructor(
    url: string,
    readonly nom: string,
    private readonly collections: Collection[],
    options: MongoClientOptions = {},
  ) {
    // La connexion s'ouvre à la première requête, et se rétablit seule après une coupure.
    this.client = new MongoClient(url, {
      maxPoolSize: Number(process.env.MONGODB_POOL_MAX ?? 10),
      serverSelectionTimeoutMS: 15_000,
      // Une écriture confirmée survit à la perte d'un serveur.
      writeConcern: { w: 'majority' },
      ...options,
    });
    this.db = this.client.db(nom);
    this.acces = new Acces(this.db);
  }

  /**
   * Exécute `travail` dans une transaction ; annule tout en cas d'erreur.
   *
   * `travail` peut être rejoué depuis le début si une autre transaction a modifié les mêmes documents :
   * il ne doit rien changer en dehors de la base (compteur, publication, appel réseau).
   */
  async transaction<T>(travail: (tx: Acces) => Promise<T>): Promise<T> {
    let dernier: Acces | undefined;
    const resultat = await this.client.withSession((session) =>
      session.withTransaction(
        () => {
          dernier = new Acces(this.db, session);
          return travail(dernier);
        },
        {
          readConcern: { level: 'snapshot' },
          writeConcern: { w: 'majority' },
          readPreference: 'primary',
        },
      ),
    );
    if (dernier?.evenementAjoute) for (const prevenir of this.ecouteurs) prevenir();
    return resultat;
  }

  /** Appelle `ecouteur` après chaque transaction qui a ajouté un événement à l'outbox. */
  surEvenement(ecouteur: () => void): () => void {
    this.ecouteurs.add(ecouteur);
    return () => this.ecouteurs.delete(ecouteur);
  }

  /** Crée ou met à jour les collections, leurs règles et leurs index. Sans effet si tout est en place. */
  async migrer(): Promise<string[]> {
    const existantes = new Map(
      (await this.db.listCollections().toArray()).map((c) => [
        c.name,
        (c as { options?: { validator?: Document } }).options?.validator,
      ]),
    );
    const creees: string[] = [];
    for (const c of [...COLLECTIONS_COMMUNES, ...this.collections]) {
      const validator = validateur(c);
      // `moderate` : un ancien document qui ne suit pas une règle ajoutée depuis reste modifiable.
      const regles = { validator, validationLevel: 'moderate' as const };
      if (!existantes.has(c.nom)) {
        try {
          await this.db.createCollection(c.nom, regles);
          creees.push(c.nom);
        } catch (e) {
          if (!(e instanceof MongoServerError) || e.code !== DEJA_CREEE) throw e;
        }
      } else if (!isDeepStrictEqual(existantes.get(c.nom), validator)) {
        await this.db.command({ collMod: c.nom, ...regles });
      }
      if (c.index?.length) await this.db.collection(c.nom).createIndexes(c.index);
    }
    return creees;
  }

  /** Lève une erreur si la base ne répond pas (vérification de santé). */
  async ping(): Promise<void> {
    await this.db.command({ ping: 1 });
  }

  /** Vide toutes les collections, sans toucher aux règles ni aux index. Tests seulement. */
  async vider(sauf: string[] = []): Promise<void> {
    if (!this.nom.includes('_test')) throw new Error(`vider() refusé sur la base ${this.nom}`);
    for (const c of [...COLLECTIONS_COMMUNES, ...this.collections])
      if (!sauf.includes(c.nom)) await this.db.collection(c.nom).deleteMany({});
  }

  async fermer(): Promise<void> {
    await this.client.close();
  }

  /** Appelé par NestJS à l'arrêt, après `onModuleDestroy` : les travaux en cours ont pu finir. */
  onApplicationShutdown(): Promise<void> {
    return this.fermer();
  }
}
