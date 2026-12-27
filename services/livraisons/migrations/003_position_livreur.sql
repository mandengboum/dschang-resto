-- Suivi sur carte : dernière position GPS envoyée par le livreur pendant la course.
-- Une seule position par course (pas de trace), effacée dès que la course n'est plus en cours.
ALTER TABLE courses
  ADD COLUMN livreur_lat         double precision,
  ADD COLUMN livreur_lng         double precision,
  ADD COLUMN livreur_position_le timestamptz;
