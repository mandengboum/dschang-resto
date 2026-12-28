-- Informations utiles des deux côtés : contact du client, table et message du restaurant.
-- NULL pour les réservations d'avant, et après la suppression du compte du client.
ALTER TABLE reservations
  ADD COLUMN contact_nom        text,
  ADD COLUMN contact_telephone  text,
  ADD COLUMN table_attribuee    text,
  ADD COLUMN message_restaurant text;

-- Événements reçus déjà traités (comptes.utilisateur.supprime), pour ignorer un `id` reçu deux fois (règle 6).
CREATE TABLE evenements_traites (
  id        uuid PRIMARY KEY,
  sujet     text        NOT NULL,
  traite_le timestamptz NOT NULL DEFAULT now()
);
