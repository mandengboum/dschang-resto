-- Commandes refusées ou annulées : un paiement réussi, avant ou après, est alors à rembourser.
CREATE TABLE commandes_closes (
  commande_id uuid PRIMARY KEY,
  close_le timestamptz NOT NULL DEFAULT now()
);

-- Un remboursement au plus par paiement, toujours du montant entier payé.
CREATE TABLE remboursements (
  paiement_id uuid PRIMARY KEY REFERENCES paiements (id),
  -- Notre référence chez l'agrégateur ; change seulement après un échec confirmé par lui.
  reference_id uuid NOT NULL,
  statut text NOT NULL DEFAULT 'a_faire' CHECK (statut IN ('a_faire', 'envoye', 'fait')),
  reference_agregateur text,
  essais integer NOT NULL DEFAULT 0,
  raison text,
  prochain_essai timestamptz NOT NULL DEFAULT now(),
  cree_le timestamptz NOT NULL DEFAULT now(),
  modifie_le timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX remboursements_a_traiter ON remboursements (prochain_essai) WHERE statut <> 'fait';
