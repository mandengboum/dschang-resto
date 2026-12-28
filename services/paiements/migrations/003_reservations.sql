-- Un paiement règle une commande ou une réservation. `commande_id` porte l'id de ce qui est payé
-- (UUID : jamais le même pour les deux) ; `commandes_closes` aussi, pour les remboursements.
ALTER TABLE paiements ADD COLUMN objet text NOT NULL DEFAULT 'commande'
  CHECK (objet IN ('commande', 'reservation'));
