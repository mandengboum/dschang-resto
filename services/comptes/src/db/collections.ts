import { instant, liste, ouNul, parmi, texte, uuid, type Collection } from '@resto/base-mongo';
import type { Langue, Role, StatutCompte } from '@resto/contracts';

/** Compte. Les noms de champs restent ceux des anciennes colonnes ; un champ vide vaut `null`. */
export interface DocUtilisateur {
  _id: string;
  nom: string;
  telephone: string | null;
  email: string | null;
  hash_mot_de_passe: string | null;
  google_sub: string | null;
  roles: Role[];
  langue: Langue;
  photo_url: string | null;
  quartier: string | null;
  adresse: string | null;
  conditions_version: string | null;
  conditions_acceptees_le: Date | null;
  statut: StatutCompte;
  motif_suspension: string | null;
  statut_modifie_le: Date | null;
  cree_le: Date;
  modifie_le: Date;
}

/** Jeton de rafraîchissement : seul son condensé est gardé. */
export interface DocJeton {
  _id: string;
  utilisateur_id: string;
  famille_id: string;
  hash: string;
  expire_le: Date;
  utilise_le: Date | null;
  revoque_le: Date | null;
  cree_le: Date;
}

/** Dernier ADMIN_MOT_DE_PASSE appliqué à un compte administrateur ; `_id` est celui du compte. */
export interface DocMotDePasseConfigure {
  _id: string;
  hash: string;
  applique_le: Date;
}

/** Valeur unique quand elle est renseignée : plusieurs comptes peuvent ne pas en avoir. */
const uniqueSiRenseigne = (champ: string, nom: string) => ({
  key: { [champ]: 1 },
  name: nom,
  unique: true,
  partialFilterExpression: { [champ]: { $type: 'string' } },
});

export const COLLECTIONS: Collection[] = [
  {
    nom: 'utilisateurs',
    champs: {
      _id: uuid,
      nom: texte,
      telephone: ouNul(texte),
      email: ouNul(texte),
      hash_mot_de_passe: ouNul(texte),
      google_sub: ouNul(texte),
      roles: liste(texte),
      langue: parmi('fr', 'en'),
      photo_url: ouNul(texte),
      quartier: ouNul(texte),
      adresse: ouNul(texte),
      conditions_version: ouNul(texte),
      conditions_acceptees_le: ouNul(instant),
      statut: parmi('actif', 'suspendu'),
      motif_suspension: ouNul(texte),
      statut_modifie_le: ouNul(instant),
      cree_le: instant,
      modifie_le: instant,
    },
    regle: {
      $and: [
        // Un compte garde toujours un moyen de se connecter.
        { $or: [{ telephone: { $type: 'string' } }, { email: { $type: 'string' } }] },
        // Version et date de l'accord aux conditions vont ensemble.
        {
          $or: [
            { conditions_version: null, conditions_acceptees_le: null },
            {
              conditions_version: { $type: 'string' },
              conditions_acceptees_le: { $type: 'date' },
            },
          ],
        },
      ],
    },
    index: [
      uniqueSiRenseigne('telephone', 'utilisateurs_telephone'),
      uniqueSiRenseigne('email', 'utilisateurs_email'),
      uniqueSiRenseigne('google_sub', 'utilisateurs_google'),
      { key: { cree_le: -1, _id: 1 }, name: 'utilisateurs_cree_le' },
    ],
  },
  {
    nom: 'jetons_rafraichissement',
    champs: {
      _id: uuid,
      utilisateur_id: uuid,
      famille_id: uuid,
      hash: texte,
      expire_le: instant,
      utilise_le: ouNul(instant),
      revoque_le: ouNul(instant),
      cree_le: instant,
    },
    index: [
      { key: { hash: 1 }, name: 'jetons_hash', unique: true },
      { key: { famille_id: 1 }, name: 'jetons_famille' },
      { key: { utilisateur_id: 1 }, name: 'jetons_utilisateur' },
    ],
  },
  {
    nom: 'mots_de_passe_configures',
    champs: { _id: uuid, hash: texte, applique_le: instant },
  },
];
