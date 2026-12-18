-- Service Restaurants : schéma initial (sprint 1).
CREATE EXTENSION IF NOT EXISTS unaccent;
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- unaccent() n'est pas IMMUTABLE : cette enveloppe permet de l'indexer.
CREATE OR REPLACE FUNCTION texte_normalise(t text) RETURNS text
  LANGUAGE sql IMMUTABLE PARALLEL SAFE STRICT
  AS $$ SELECT lower(public.unaccent('public.unaccent'::regdictionary, t)) $$;

CREATE TABLE quartiers (
  code        text PRIMARY KEY,
  libelle_fr  text NOT NULL,
  libelle_en  text NOT NULL,
  ordre       integer NOT NULL DEFAULT 0
);

CREATE TABLE cuisines (
  code        text PRIMARY KEY,
  libelle_fr  text NOT NULL,
  libelle_en  text NOT NULL,
  ordre       integer NOT NULL DEFAULT 0
);

CREATE TABLE restaurants (
  id                         uuid PRIMARY KEY,
  proprietaire_id            uuid NOT NULL,
  nom                        text NOT NULL,
  description                text,
  adresse                    text NOT NULL,
  quartier                   text NOT NULL REFERENCES quartiers(code),
  telephone                  text NOT NULL,
  photos                     text[] NOT NULL DEFAULT '{}',
  position_lat               double precision,
  position_lng               double precision,
  statut                     text NOT NULL DEFAULT 'en_attente'
                             CHECK (statut IN ('en_attente', 'valide', 'suspendu', 'refuse')),
  motif_statut               text,
  livraison                  boolean NOT NULL DEFAULT false,
  emporter                   boolean NOT NULL DEFAULT false,
  reservation                boolean NOT NULL DEFAULT false,
  frais_livraison            integer NOT NULL DEFAULT 0 CHECK (frais_livraison >= 0),
  zone_livraison             text[] NOT NULL DEFAULT '{}',
  places_par_creneau         integer NOT NULL DEFAULT 0 CHECK (places_par_creneau >= 0),
  duree_creneau_minutes      integer NOT NULL DEFAULT 60
                             CHECK (duree_creneau_minutes IN (30, 60, 90, 120)),
  delai_preparation_minutes  integer NOT NULL DEFAULT 20 CHECK (delai_preparation_minutes >= 5),
  cree_le                    timestamptz NOT NULL DEFAULT now(),
  modifie_le                 timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX restaurants_statut_idx ON restaurants (statut);
CREATE INDEX restaurants_proprietaire_idx ON restaurants (proprietaire_id);
CREATE INDEX restaurants_quartier_idx ON restaurants (quartier);

CREATE TABLE restaurant_cuisines (
  restaurant_id  uuid NOT NULL REFERENCES restaurants(id) ON DELETE CASCADE,
  cuisine        text NOT NULL REFERENCES cuisines(code),
  PRIMARY KEY (restaurant_id, cuisine)
);
CREATE INDEX restaurant_cuisines_cuisine_idx ON restaurant_cuisines (cuisine);

-- Jour ISO : 1 = lundi … 7 = dimanche. fermeture < ouverture : la plage finit le lendemain ;
-- fermeture = ouverture : 24 h à partir de l'ouverture.
CREATE TABLE horaires (
  restaurant_id  uuid NOT NULL REFERENCES restaurants(id) ON DELETE CASCADE,
  jour           smallint NOT NULL CHECK (jour BETWEEN 1 AND 7),
  ouverture      time NOT NULL,
  fermeture      time NOT NULL
);
CREATE INDEX horaires_restaurant_idx ON horaires (restaurant_id);

CREATE TABLE plats (
  id             uuid PRIMARY KEY,
  restaurant_id  uuid NOT NULL REFERENCES restaurants(id) ON DELETE CASCADE,
  nom            text NOT NULL,
  description    text,
  categorie      text NOT NULL DEFAULT 'plat'
                 CHECK (categorie IN ('entree', 'plat', 'boisson', 'dessert')),
  prix           integer NOT NULL CHECK (prix >= 0),
  photo_url      text,
  disponible     boolean NOT NULL DEFAULT true,
  supprime_le    timestamptz,
  cree_le        timestamptz NOT NULL DEFAULT now(),
  modifie_le     timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX plats_restaurant_idx ON plats (restaurant_id) WHERE supprime_le IS NULL;
CREATE INDEX plats_nom_trgm_idx ON plats USING gin (texte_normalise(nom) gin_trgm_ops);

-- Événements à publier sur NATS, écrits dans la même transaction que la donnée (règle 6).
CREATE TABLE outbox (
  id          uuid PRIMARY KEY,
  sujet       text NOT NULL,
  enveloppe   jsonb NOT NULL,
  cree_le     timestamptz NOT NULL DEFAULT now(),
  publie_le   timestamptz
);
CREATE INDEX outbox_a_publier_idx ON outbox (cree_le) WHERE publie_le IS NULL;
