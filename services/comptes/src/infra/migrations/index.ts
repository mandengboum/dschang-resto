// Migrations versionnées, appliquées dans l'ordre au démarrage (voir migrer.ts).
// Ne jamais modifier une migration publiée : en ajouter une nouvelle.

export const MIGRATIONS: ReadonlyArray<{ version: string; sql: string }> = [
  {
    version: '001_initial',
    sql: `
      CREATE TABLE utilisateurs (
        id uuid PRIMARY KEY,
        nom text NOT NULL,
        telephone text UNIQUE,
        email text UNIQUE,
        hash_mot_de_passe text,
        roles text[] NOT NULL,
        langue text NOT NULL DEFAULT 'fr' CHECK (langue IN ('fr', 'en')),
        cree_le timestamptz NOT NULL DEFAULT now(),
        modifie_le timestamptz NOT NULL DEFAULT now(),
        CHECK (telephone IS NOT NULL OR email IS NOT NULL)
      );

      CREATE TABLE jetons_rafraichissement (
        id uuid PRIMARY KEY,
        utilisateur_id uuid NOT NULL REFERENCES utilisateurs (id) ON DELETE CASCADE,
        famille_id uuid NOT NULL,
        hash text NOT NULL UNIQUE,
        expire_le timestamptz NOT NULL,
        utilise_le timestamptz,
        revoque_le timestamptz,
        cree_le timestamptz NOT NULL DEFAULT now()
      );
      CREATE INDEX jetons_famille_idx ON jetons_rafraichissement (famille_id);

      CREATE TABLE outbox (
        id uuid PRIMARY KEY,
        sujet text NOT NULL,
        enveloppe jsonb NOT NULL,
        cree_le timestamptz NOT NULL DEFAULT now(),
        publie_le timestamptz
      );
      CREATE INDEX outbox_a_publier_idx ON outbox (cree_le) WHERE publie_le IS NULL;
    `,
  },
  {
    version: '002_statut_compte',
    sql: `
      ALTER TABLE utilisateurs
        ADD COLUMN statut text NOT NULL DEFAULT 'actif' CHECK (statut IN ('actif', 'suspendu')),
        ADD COLUMN motif_suspension text,
        ADD COLUMN statut_modifie_le timestamptz;
      CREATE INDEX utilisateurs_cree_le_idx ON utilisateurs (cree_le DESC, id);
    `,
  },
  {
    version: '003_profil_google',
    sql: `
      ALTER TABLE utilisateurs
        ADD COLUMN google_sub text UNIQUE,
        ADD COLUMN photo_url text,
        ADD COLUMN quartier text,
        ADD COLUMN adresse text;
    `,
  },
  {
    version: '004_conditions',
    sql: `
      ALTER TABLE utilisateurs
        ADD COLUMN conditions_version text,
        ADD COLUMN conditions_acceptees_le timestamptz,
        ADD CHECK ((conditions_version IS NULL) = (conditions_acceptees_le IS NULL));
      -- Le téléphone et l'e-mail ne voyagent plus dans les événements : aucun service ne les lit.
      UPDATE outbox SET enveloppe = enveloppe #- '{donnees,telephone}' #- '{donnees,email}'
       WHERE sujet = 'comptes.utilisateur.cree';
    `,
  },
  {
    version: '005_role_client_pour_tous',
    sql: `
      -- Tout compte est aussi client. L'événement met à jour les rôles connus de Notifications.
      WITH maj AS (
        UPDATE utilisateurs
           SET roles = ARRAY['client'] || roles, modifie_le = now()
         WHERE NOT 'client' = ANY (roles)
        RETURNING id, roles
      ), evenements AS (
        SELECT gen_random_uuid() AS evenement_id, id, roles FROM maj
      )
      INSERT INTO outbox (id, sujet, enveloppe)
      SELECT evenement_id, 'comptes.utilisateur.roles_modifies', jsonb_build_object(
               'id', evenement_id,
               'sujet', 'comptes.utilisateur.roles_modifies',
               'version', 1,
               'produitLe', to_char(now() AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'),
               'donnees', jsonb_build_object('utilisateurId', id, 'roles', to_jsonb(roles)))
        FROM evenements;
    `,
  },
];
