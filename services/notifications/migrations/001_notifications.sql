-- Service Notifications : appareils FCM, boîte de notifications, annonces, rappels programmés.

-- Jetons Firebase Cloud Messaging. Un jeton appartient à un seul utilisateur (le dernier qui l'a enregistré).
CREATE TABLE appareils (
  jeton_fcm      text PRIMARY KEY,
  utilisateur_id uuid        NOT NULL,
  plateforme     text        NOT NULL CHECK (plateforme IN ('android', 'ios', 'web')),
  cree_le        timestamptz NOT NULL DEFAULT now(),
  maj_le         timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX appareils_utilisateur ON appareils (utilisateur_id);

-- Boîte de notifications : textes déjà composés dans la langue du destinataire.
CREATE TABLE notifications (
  id             uuid PRIMARY KEY,
  utilisateur_id uuid        NOT NULL,
  type           text        NOT NULL,
  titre          text        NOT NULL,
  texte          text        NOT NULL,
  lien           text,
  lue            boolean     NOT NULL DEFAULT false,
  -- Événement d'origine (ou rappel, ou annonce) : un seul exemplaire par destinataire.
  origine        text        NOT NULL,
  cree_le        timestamptz NOT NULL DEFAULT clock_timestamp(),
  UNIQUE (origine, utilisateur_id)
);
CREATE INDEX notifications_boite ON notifications (utilisateur_id, cree_le DESC, id DESC);
CREATE INDEX notifications_non_lues ON notifications (utilisateur_id) WHERE NOT lue;

-- Utilisateurs connus, pour la langue de secours et le ciblage des annonces par rôle.
CREATE TABLE utilisateurs (
  id      uuid PRIMARY KEY,
  roles   text[]      NOT NULL DEFAULT '{}',
  langue  text        CHECK (langue IN ('fr', 'en')),
  maj_le  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX utilisateurs_roles ON utilisateurs USING gin (roles);

-- Propriétaire de chaque restaurant (cache de restaurants.restaurant.resume et des événements Restaurants).
CREATE TABLE proprietaires (
  restaurant_id   uuid PRIMARY KEY,
  proprietaire_id uuid        NOT NULL,
  nom             text,
  maj_le          timestamptz NOT NULL DEFAULT now()
);

-- Réservations vues passer (date et heure ne sont que dans reservations.reservation.creee).
CREATE TABLE reservations (
  id            uuid PRIMARY KEY,
  restaurant_id uuid NOT NULL,
  client_id     uuid NOT NULL,
  date          date NOT NULL,
  heure         text NOT NULL,
  personnes     int  NOT NULL
);

-- Rappels programmés : relus chaque minute ; supprimés si la réservation est annulée.
CREATE TABLE rappels (
  reservation_id uuid PRIMARY KEY REFERENCES reservations (id),
  -- Début du créneau et heure d'envoi (créneau − 2 h) ; un rappel dont le créneau est passé n'est pas envoyé.
  creneau_le     timestamptz NOT NULL,
  envoyer_le     timestamptz NOT NULL,
  envoye_le      timestamptz
);
CREATE INDEX rappels_a_envoyer ON rappels (envoyer_le) WHERE envoye_le IS NULL;

-- Annonces de l'admin ; les destinataires sont servis par le consommateur de notifications.annonce.publiee.
CREATE TABLE annonces (
  id       uuid PRIMARY KEY,
  admin_id uuid        NOT NULL,
  cible    text        NOT NULL CHECK (cible IN ('tous', 'client', 'restaurateur', 'livreur')),
  titre_fr text        NOT NULL,
  titre_en text        NOT NULL,
  texte_fr text        NOT NULL,
  texte_en text        NOT NULL,
  cree_le  timestamptz NOT NULL DEFAULT now()
);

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
