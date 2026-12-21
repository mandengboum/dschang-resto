-- Photos envoyées depuis l'app (restaurants, plats, profils, pièces d'identité) et
-- informations du restaurant demandées à l'inscription : responsable, papiers, encaissement.

-- Images stockées dans PostgreSQL (pas de service externe à configurer) : 2 Mo max chacune.
-- Une image `privee` (pièce d'identité) n'est servie qu'à son propriétaire et aux admins.
CREATE TABLE images (
  id               uuid PRIMARY KEY,
  proprietaire_id  uuid NOT NULL,
  type_mime        text NOT NULL CHECK (type_mime IN ('image/jpeg', 'image/png', 'image/webp')),
  octets           bytea NOT NULL,
  taille           integer NOT NULL CHECK (taille > 0 AND taille <= 2097152),
  privee           boolean NOT NULL DEFAULT false,
  cree_le          timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX images_proprietaire_idx ON images (proprietaire_id, cree_le DESC);

ALTER TABLE restaurants
  -- Public : logo, contact WhatsApp et e-mail.
  ADD COLUMN logo_url             text,
  ADD COLUMN whatsapp             text,
  ADD COLUMN email_contact        text,
  -- Réservé au propriétaire et à l'admin : responsable, papiers, compte d'encaissement.
  ADD COLUMN responsable_nom      text,
  ADD COLUMN responsable_fonction text CHECK (responsable_fonction IN ('proprietaire', 'gerant')),
  ADD COLUMN responsable_cni      text,
  ADD COLUMN niu                  text,
  ADD COLUMN rccm                 text,
  ADD COLUMN momo_operateur       text CHECK (momo_operateur IN ('mtn', 'orange')),
  ADD COLUMN momo_numero          text,
  ADD COLUMN momo_titulaire       text;
