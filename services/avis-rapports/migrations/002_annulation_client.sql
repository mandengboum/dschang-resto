-- Commande annulée par le client avant acceptation : aucune commission pour le restaurant.
ALTER TABLE ventes_commandes ADD COLUMN annulee_par_client boolean NOT NULL DEFAULT false;
