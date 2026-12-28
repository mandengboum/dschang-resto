import { BaseMongo, urlMongo } from '@resto/base-mongo';
import { COLLECTIONS } from './collections.js';
import { chargerDemo } from './demo.js';
import { chargerReferences } from './references.js';

/** Base MongoDB du service (`restaurants`), sur le serveur donné par `MONGODB_URL`. */
export class Base extends BaseMongo {
  constructor(nom = 'restaurants', url = urlMongo()) {
    super(url, nom, COLLECTIONS);
  }

  /** Collections, puis quartiers et types de cuisine. */
  override async migrer(): Promise<string[]> {
    const creees = await super.migrer();
    await chargerReferences(this.acces);
    return creees;
  }

  /** Restaurants de démo (idempotent). */
  chargerDemo(): Promise<void> {
    return this.transaction(chargerDemo);
  }
}
