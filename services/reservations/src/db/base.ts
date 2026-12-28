import { BaseMongo, urlMongo } from '@resto/base-mongo';
import { COLLECTIONS } from './collections.js';

/** Base MongoDB du service (`reservations`), sur le serveur donné par `MONGODB_URL`. */
export class Base extends BaseMongo {
  constructor(nom = 'reservations', url = urlMongo()) {
    super(url, nom, COLLECTIONS);
  }
}
