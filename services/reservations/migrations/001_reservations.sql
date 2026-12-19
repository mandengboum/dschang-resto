-- Réservations de table et occupation par créneau.
CREATE TABLE reservations (
  id             uuid PRIMARY KEY,
  restaurant_id  uuid        NOT NULL,
  restaurant_nom text        NOT NULL,
  client_id      uuid        NOT NULL,
  date           date        NOT NULL,
  heure          char(5)     NOT NULL CHECK (heure ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'),
  personnes      integer     NOT NULL CHECK (personnes BETWEEN 1 AND 50),
  note           text,
  statut         text        NOT NULL
                 CHECK (statut IN ('demandee', 'confirmee', 'refusee', 'annulee', 'honoree', 'absent')),
  cree_le        timestamptz NOT NULL DEFAULT now(),
  modifie_le     timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX reservations_restaurant_date ON reservations (restaurant_id, date, heure);
CREATE INDEX reservations_client ON reservations (client_id, date DESC);

-- Personnes placées (réservations demandee ou confirmee) par créneau.
-- La réservation incrémente cette ligne par un seul UPSERT conditionnel : pas de surréservation sous concurrence.
CREATE TABLE occupation_creneaux (
  restaurant_id uuid    NOT NULL,
  date          date    NOT NULL,
  heure         char(5) NOT NULL,
  places_prises integer NOT NULL CHECK (places_prises >= 0),
  PRIMARY KEY (restaurant_id, date, heure)
);

CREATE TABLE historique_statuts (
  id                bigserial PRIMARY KEY,
  reservation_id    uuid        NOT NULL REFERENCES reservations (id),
  ancien            text,
  nouveau           text        NOT NULL,
  par_utilisateur_id uuid       NOT NULL,
  le                timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX historique_statuts_reservation ON historique_statuts (reservation_id);

-- Événements à publier sur NATS, écrits dans la même transaction que la donnée (règle 6).
CREATE TABLE outbox (
  id        uuid PRIMARY KEY,
  sujet     text        NOT NULL,
  enveloppe jsonb       NOT NULL,
  cree_le   timestamptz NOT NULL DEFAULT clock_timestamp(),
  publie_le timestamptz
);
CREATE INDEX outbox_a_publier ON outbox (cree_le) WHERE publie_le IS NULL;
