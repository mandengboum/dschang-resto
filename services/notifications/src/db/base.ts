import { BaseMongo, urlMongo } from '@resto/base-mongo';
import { COLLECTIONS } from './collections.js';

/** Base MongoDB du service (`notifications`), sur le serveur donné par `MONGODB_URL`. */
export class Base extends BaseMongo {
  constructor(nom = 'notifications', url = urlMongo()) {
    super(url, nom, COLLECTIONS);
  }
}
