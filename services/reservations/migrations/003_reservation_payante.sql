-- Réservation payante : type de table, prix figé, part de la plateforme et suivi du paiement.
-- Les réservations d'avant restent gratuites : prix 0 et statut_paiement NULL.
ALTER TABLE reservations
  ADD COLUMN type_table_id   uuid,
  ADD COLUMN type_table      text,
  ADD COLUMN prix            integer NOT NULL DEFAULT 0 CHECK (prix >= 0),
  ADD COLUMN commission      integer NOT NULL DEFAULT 0 CHECK (commission >= 0 AND commission <= prix),
  ADD COLUMN statut_paiement text
             CHECK (statut_paiement IN ('en_attente', 'reussi', 'echoue', 'rembourse')),
  ADD COLUMN payer_avant     timestamptz;
-- Le type « Standard » par défaut porte l'id du restaurant (voir le service Restaurants).
UPDATE reservations SET type_table_id = restaurant_id;
ALTER TABLE reservations ALTER COLUMN type_table_id SET NOT NULL;
CREATE INDEX reservations_demandees ON reservations (date) WHERE statut = 'demandee';

-- Les places se comptent désormais par type de table.
ALTER TABLE occupation_creneaux ADD COLUMN type_table_id uuid;
UPDATE occupation_creneaux SET type_table_id = restaurant_id;
ALTER TABLE occupation_creneaux
  ALTER COLUMN type_table_id SET NOT NULL,
  DROP CONSTRAINT occupation_creneaux_pkey,
  ADD PRIMARY KEY (restaurant_id, date, heure, type_table_id);
