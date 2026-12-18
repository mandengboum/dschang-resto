-- Sprint 2 : note moyenne et nombre d'avis, tenus à partir des événements du service Avis.
-- Valeurs reprises telles quelles des événements (aucun recalcul ici).
ALTER TABLE restaurants
  ADD COLUMN note_moyenne double precision,
  ADD COLUMN nombre_avis integer NOT NULL DEFAULT 0 CHECK (nombre_avis >= 0),
  -- Date d'émission (produitLe) du dernier événement appliqué : un événement plus ancien est ignoré.
  ADD COLUMN avis_maj_le timestamptz;

-- Enveloppes déjà traitées (idempotence des consommateurs, par id d'enveloppe).
CREATE TABLE evenements_traites (
  id         uuid PRIMARY KEY,
  sujet      text NOT NULL,
  traite_le  timestamptz NOT NULL DEFAULT now()
);
