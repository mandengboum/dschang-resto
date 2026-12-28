import type { Document, IndexDescription } from 'mongodb';

// Petites briques pour décrire une collection : champs obligatoires, valeurs permises, index.
// MongoDB refuse alors un document mal formé, comme le faisaient les contraintes CHECK et NOT NULL.

/** Collection d'un service, créée au démarrage avec ses règles et ses index. */
export interface Collection {
  nom: string;
  /** Champs obligatoires et leurs règles (`$jsonSchema`). Un champ facultatif vaut `null`, jamais absent. */
  champs: Record<string, Document>;
  /** Règle entre plusieurs champs, en plus de `champs` (filtre MongoDB). */
  regle?: Document;
  index?: IndexDescription[];
}

export const uuid: Document = {
  bsonType: 'string',
  pattern: '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
};
export const texte: Document = { bsonType: 'string' };
export const booleen: Document = { bsonType: 'bool' };
export const instant: Document = { bsonType: 'date' };
/** Jour `AAAA-MM-JJ`, heure de Dschang. */
export const jour: Document = { bsonType: 'string', pattern: '^\\d{4}-\\d{2}-\\d{2}$' };
/** Heure `HH:MM`, heure de Dschang. */
export const heure: Document = { bsonType: 'string', pattern: '^\\d{2}:\\d{2}$' };
export const objet: Document = { bsonType: 'object' };
export const octets: Document = { bsonType: 'binData' };

export const nombre = (min?: number, max?: number): Document => ({
  bsonType: 'number',
  ...(min === undefined ? {} : { minimum: min }),
  ...(max === undefined ? {} : { maximum: max }),
});
export const entier = (min?: number, max?: number): Document => ({
  ...nombre(min, max),
  multipleOf: 1,
});
export const parmi = (...valeurs: readonly string[]): Document => ({ enum: [...valeurs] });
export const liste = (element: Document): Document => ({ bsonType: 'array', items: element });
/** Champ facultatif : `null` ou la règle donnée. */
export const ouNul = (regle: Document): Document => ({ anyOf: [{ bsonType: 'null' }, regle] });
/** Sous-document dont tous les champs donnés sont obligatoires. */
export const sousDocument = (champs: Record<string, Document>): Document => ({
  bsonType: 'object',
  required: Object.keys(champs),
  properties: champs,
});

export function validateur(c: Collection): Document {
  return {
    $jsonSchema: {
      bsonType: 'object',
      required: ['_id', ...Object.keys(c.champs).filter((k) => k !== '_id')],
      properties: c.champs,
    },
    ...c.regle,
  };
}

/** Collections techniques présentes dans chaque base (voir `outbox.ts`). */
export const COLLECTIONS_COMMUNES: Collection[] = [
  {
    // Événements à publier sur NATS, écrits dans la même transaction que la donnée (règle 6).
    nom: 'outbox',
    champs: {
      _id: uuid,
      sujet: texte,
      enveloppe: objet,
      cree_le: instant,
      publie_le: ouNul(instant),
    },
    index: [
      { key: { publie_le: 1, cree_le: 1, ordre: 1 }, name: 'outbox_a_publier' },
      // Un événement publié est effacé au bout de 30 jours ; un événement en attente ne l'est jamais.
      { key: { publie_le: 1 }, name: 'outbox_purge', expireAfterSeconds: 30 * 24 * 3600 },
    ],
  },
  // Événements reçus déjà traités, pour ignorer un `id` reçu deux fois (règle 6).
  { nom: 'evenements_traites', champs: { _id: texte, sujet: texte, traite_le: instant } },
  // Verrous nommés : relais de l'outbox, opérations à faire une par une.
  { nom: 'verrous', champs: { _id: texte } },
];
