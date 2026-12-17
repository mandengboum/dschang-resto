-- Paiements Mobile Money. Aucune donnée de compte stockée hormis le numéro masqué.
CREATE TABLE paiements (
  id uuid PRIMARY KEY,
  commande_id uuid NOT NULL,
  client_id uuid NOT NULL,
  montant integer NOT NULL CHECK (montant >= 0),
  operateur text NOT NULL CHECK (operateur IN ('mtn', 'orange')),
  fournisseur text NOT NULL,
  statut text NOT NULL CHECK (statut IN ('en_attente', 'reussi', 'echoue', 'rembourse')),
  raison text,
  telephone_masque text NOT NULL,
  reference_agregateur text,
  cree_le timestamptz NOT NULL DEFAULT now(),
  modifie_le timestamptz NOT NULL DEFAULT now()
);

-- Une commande n'a jamais deux paiements actifs (protège contre deux POST simultanés).
CREATE UNIQUE INDEX paiements_un_actif_par_commande
  ON paiements (commande_id) WHERE statut IN ('en_attente', 'reussi');
CREATE UNIQUE INDEX paiements_reference
  ON paiements (fournisseur, reference_agregateur) WHERE reference_agregateur IS NOT NULL;
CREATE INDEX paiements_en_attente ON paiements (cree_le) WHERE statut = 'en_attente';

-- Événements écrits dans la même transaction que le paiement, publiés ensuite sur NATS.
CREATE TABLE outbox (
  id uuid PRIMARY KEY,
  sujet text NOT NULL,
  evenement jsonb NOT NULL,
  cree_le timestamptz NOT NULL DEFAULT now(),
  publie_le timestamptz
);
CREATE INDEX outbox_a_publier ON outbox (cree_le) WHERE publie_le IS NULL;
