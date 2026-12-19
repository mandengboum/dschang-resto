-- Livreurs (id = id du compte utilisateur), collaborations, courses et leur historique.
CREATE TABLE livreurs (
  id                 uuid PRIMARY KEY,
  nom                text        NOT NULL,
  telephone          text        NOT NULL,
  type               text        NOT NULL CHECK (type IN ('restaurant', 'independant')),
  statut             text        NOT NULL CHECK (statut IN ('en_attente', 'valide', 'suspendu', 'refuse')),
  disponible         boolean     NOT NULL DEFAULT false,
  moyen              text        CHECK (moyen IN ('moto', 'velo', 'pied', 'voiture')),
  piece_identite_url text,
  -- Livreur propre à un restaurant : ce restaurant ; indépendant : NULL.
  restaurant_id      uuid,
  motif              text,
  cree_le            timestamptz NOT NULL DEFAULT now(),
  modifie_le         timestamptz NOT NULL DEFAULT now(),
  CHECK ((type = 'restaurant') = (restaurant_id IS NOT NULL))
);
CREATE INDEX livreurs_restaurant ON livreurs (restaurant_id) WHERE restaurant_id IS NOT NULL;
CREATE INDEX livreurs_statut ON livreurs (statut, cree_le) WHERE type = 'independant';

-- Noms des restaurants connus (requête restaurants.restaurant.resume), pour l'affichage seulement.
CREATE TABLE restaurants_noms (
  restaurant_id uuid PRIMARY KEY,
  nom           text        NOT NULL,
  lu_le         timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE collaborations (
  id            uuid PRIMARY KEY,
  livreur_id    uuid        NOT NULL REFERENCES livreurs (id),
  restaurant_id uuid        NOT NULL,
  statut        text        NOT NULL CHECK (statut IN ('demandee', 'acceptee', 'refusee', 'terminee')),
  message       text,
  motif         text,
  cree_le       timestamptz NOT NULL DEFAULT now(),
  modifie_le    timestamptz NOT NULL DEFAULT now()
);
-- Une seule demande ou collaboration active par couple livreur-restaurant.
CREATE UNIQUE INDEX collaborations_active
  ON collaborations (livreur_id, restaurant_id) WHERE statut IN ('demandee', 'acceptee');
CREATE INDEX collaborations_restaurant ON collaborations (restaurant_id, cree_le DESC);

CREATE TABLE courses (
  id                 uuid PRIMARY KEY,
  commande_id        uuid        NOT NULL UNIQUE,
  restaurant_id      uuid        NOT NULL,
  client_id          uuid        NOT NULL,
  livreur_id         uuid        REFERENCES livreurs (id),
  statut             text        NOT NULL
                     CHECK (statut IN ('a_attribuer', 'proposee', 'acceptee', 'recuperee', 'livree', 'annulee')),
  mode_paiement      text        NOT NULL CHECK (mode_paiement IN ('especes', 'mobile_money')),
  frais_livraison    integer     NOT NULL CHECK (frais_livraison >= 0),
  a_encaisser        integer     NOT NULL CHECK (a_encaisser >= 0),
  especes_encaissees integer     CHECK (especes_encaissees >= 0),
  -- Adresse lue par commandes.commande.livraison ; NULL tant que Commandes n'a pas répondu.
  livraison          jsonb,
  -- Code de remise chiffré AES-256-GCM (iv:tag:texte, base64), jamais en clair.
  code_chiffre       text        NOT NULL,
  essais_code        integer     NOT NULL DEFAULT 0,
  livree_le          timestamptz,
  cree_le            timestamptz NOT NULL DEFAULT now(),
  modifie_le         timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX courses_livreur ON courses (livreur_id, cree_le DESC) WHERE livreur_id IS NOT NULL;
CREATE INDEX courses_restaurant ON courses (restaurant_id, cree_le DESC);
CREATE INDEX courses_gains ON courses (livreur_id, livree_le) WHERE statut = 'livree';

CREATE TABLE historique_courses (
  id                 bigserial PRIMARY KEY,
  course_id          uuid        NOT NULL REFERENCES courses (id),
  ancien             text,
  nouveau            text        NOT NULL,
  livreur_id         uuid,
  par_utilisateur_id uuid,
  note               text,
  le                 timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX historique_courses_course ON historique_courses (course_id, id);

-- Événements à publier sur NATS, écrits dans la même transaction que la donnée (règle 6).
CREATE TABLE outbox (
  id        uuid PRIMARY KEY,
  sujet     text        NOT NULL,
  enveloppe jsonb       NOT NULL,
  cree_le   timestamptz NOT NULL DEFAULT clock_timestamp(),
  publie_le timestamptz
);
CREATE INDEX outbox_a_publier ON outbox (cree_le) WHERE publie_le IS NULL;

-- Événements reçus déjà traités (commandes.commande.*), pour ignorer un `id` reçu deux fois (règle 6).
CREATE TABLE evenements_traites (
  id        uuid PRIMARY KEY,
  sujet     text        NOT NULL,
  traite_le timestamptz NOT NULL DEFAULT now()
);
