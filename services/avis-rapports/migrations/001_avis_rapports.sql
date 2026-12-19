-- Avis des clients et réponses des restaurateurs.
CREATE TABLE avis (
  id               uuid PRIMARY KEY,
  restaurant_id    uuid        NOT NULL,
  client_id        uuid        NOT NULL,
  client_nom       text,
  note             smallint    NOT NULL CHECK (note BETWEEN 1 AND 5),
  commentaire      text,
  statut           text        NOT NULL DEFAULT 'publie' CHECK (statut IN ('publie', 'masque')),
  motif_moderation text,
  modere_par       uuid,
  reponse_texte    text,
  reponse_le       timestamptz,
  cree_le          timestamptz NOT NULL DEFAULT now(),
  modifie_le       timestamptz NOT NULL DEFAULT now(),
  -- Un avis par client et par restaurant (modifiable).
  UNIQUE (restaurant_id, client_id)
);
CREATE INDEX avis_restaurant ON avis (restaurant_id, statut, cree_le DESC);
CREATE INDEX avis_statut ON avis (statut, cree_le DESC);

-- Vue de lecture des ventes, construite uniquement depuis les événements commandes.* (jamais la base Commandes).
-- Les montants sont nuls tant que `commandes.commande.creee` n'est pas reçu (statut_change arrivé avant).
CREATE TABLE ventes_commandes (
  commande_id      uuid PRIMARY KEY,
  restaurant_id    uuid        NOT NULL,
  client_id        uuid        NOT NULL,
  mode             text        NOT NULL,
  mode_paiement    text,
  statut           text        NOT NULL,
  statut_paiement  text,
  sous_total       integer,
  frais_livraison  integer,
  total            integer,
  commission       integer,
  cree_le          timestamptz NOT NULL,
  lignes_chargees  boolean     NOT NULL DEFAULT false,
  essais_lignes    integer     NOT NULL DEFAULT 0
);
CREATE INDEX ventes_commandes_restaurant ON ventes_commandes (restaurant_id, cree_le);
CREATE INDEX ventes_commandes_date ON ventes_commandes (cree_le);
CREATE INDEX ventes_commandes_lignes ON ventes_commandes (commande_id) WHERE NOT lignes_chargees;

-- Lignes figées, relues une fois par `commandes.commande.lire`.
CREATE TABLE ventes_lignes (
  commande_id   uuid    NOT NULL REFERENCES ventes_commandes (commande_id) ON DELETE CASCADE,
  rang          integer NOT NULL,
  plat_id       uuid    NOT NULL,
  nom           text    NOT NULL,
  prix_unitaire integer NOT NULL,
  quantite      integer NOT NULL,
  PRIMARY KEY (commande_id, rang)
);

CREATE TABLE ventes_reservations (
  reservation_id uuid PRIMARY KEY,
  restaurant_id  uuid    NOT NULL,
  client_id      uuid    NOT NULL,
  date           date,
  personnes      integer,
  statut         text    NOT NULL
);
CREATE INDEX ventes_reservations_restaurant ON ventes_reservations (restaurant_id, date);

-- Événements à publier sur NATS, écrits dans la même transaction que la donnée (règle 6).
CREATE TABLE outbox (
  id        uuid PRIMARY KEY,
  sujet     text        NOT NULL,
  enveloppe jsonb       NOT NULL,
  cree_le   timestamptz NOT NULL DEFAULT clock_timestamp(),
  publie_le timestamptz
);
CREATE INDEX outbox_a_publier ON outbox (cree_le) WHERE publie_le IS NULL;

-- Événements reçus déjà traités, pour ignorer un `id` reçu deux fois (règle 6).
CREATE TABLE evenements_traites (
  id        uuid PRIMARY KEY,
  sujet     text        NOT NULL,
  traite_le timestamptz NOT NULL DEFAULT now()
);
