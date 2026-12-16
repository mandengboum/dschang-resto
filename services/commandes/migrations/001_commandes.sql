-- Commandes, lignes aux prix figés, historique des statuts.
CREATE TABLE commandes (
  id                uuid PRIMARY KEY,
  restaurant_id     uuid        NOT NULL,
  sequence          integer     NOT NULL CHECK (sequence > 0),
  numero            text        NOT NULL,
  restaurant_nom    text        NOT NULL,
  client_id         uuid        NOT NULL,
  mode              text        NOT NULL CHECK (mode IN ('sur_place', 'emporter', 'livraison')),
  mode_paiement     text        NOT NULL CHECK (mode_paiement IN ('especes', 'mobile_money')),
  statut_paiement   text        NOT NULL
                    CHECK (statut_paiement IN ('en_attente', 'reussi', 'echoue', 'rembourse', 'a_encaisser')),
  statut            text        NOT NULL
                    CHECK (statut IN ('recue', 'acceptee', 'refusee', 'en_preparation', 'prete',
                                      'en_route', 'livree', 'servie', 'annulee')),
  sous_total        integer     NOT NULL CHECK (sous_total >= 0),
  frais_livraison   integer     NOT NULL CHECK (frais_livraison >= 0),
  total             integer     NOT NULL CHECK (total >= 0),
  commission        integer     NOT NULL CHECK (commission >= 0),
  livraison         jsonb,
  table_numero      text,
  cree_le           timestamptz NOT NULL DEFAULT now(),
  modifie_le        timestamptz NOT NULL DEFAULT now(),
  UNIQUE (restaurant_id, sequence)
);
CREATE INDEX commandes_client ON commandes (client_id, cree_le DESC);
CREATE INDEX commandes_restaurant ON commandes (restaurant_id, cree_le DESC);

-- Dernier numéro attribué par restaurant (DR-0001, DR-0002…), incrémenté par un UPSERT qui verrouille la ligne.
CREATE TABLE compteurs_numeros (
  restaurant_id uuid    PRIMARY KEY,
  dernier       integer NOT NULL
);

CREATE TABLE lignes_commande (
  commande_id   uuid    NOT NULL REFERENCES commandes (id),
  rang          integer NOT NULL,
  plat_id       uuid    NOT NULL,
  nom           text    NOT NULL,
  prix_unitaire integer NOT NULL CHECK (prix_unitaire >= 0),
  quantite      integer NOT NULL CHECK (quantite BETWEEN 1 AND 50),
  note          text,
  PRIMARY KEY (commande_id, rang)
);

CREATE TABLE historique_statuts (
  id                 bigserial PRIMARY KEY,
  commande_id        uuid        NOT NULL REFERENCES commandes (id),
  ancien             text,
  nouveau            text        NOT NULL,
  par_utilisateur_id uuid        NOT NULL,
  motif              text,
  le                 timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX historique_statuts_commande ON historique_statuts (commande_id, id);

-- Événements à publier sur NATS, écrits dans la même transaction que la donnée (règle 6).
CREATE TABLE outbox (
  id        uuid PRIMARY KEY,
  sujet     text        NOT NULL,
  enveloppe jsonb       NOT NULL,
  cree_le   timestamptz NOT NULL DEFAULT clock_timestamp(),
  publie_le timestamptz
);
CREATE INDEX outbox_a_publier ON outbox (cree_le) WHERE publie_le IS NULL;

-- Événements reçus déjà traités (paiements.paiement.*), pour ignorer un `id` reçu deux fois (règle 6).
CREATE TABLE evenements_traites (
  id         uuid PRIMARY KEY,
  sujet      text        NOT NULL,
  traite_le  timestamptz NOT NULL DEFAULT now()
);
