-- Prix payé et part de la plateforme ; 0 pour les réservations gratuites d'avant.
ALTER TABLE ventes_reservations
  ADD COLUMN prix               integer NOT NULL DEFAULT 0,
  ADD COLUMN commission         integer NOT NULL DEFAULT 0,
  ADD COLUMN annulee_par_client boolean NOT NULL DEFAULT false;
