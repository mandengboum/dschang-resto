-- Réservation payante : types de table (prix fixé par le restaurant) et tranches horaires réservables.
-- Listes remplacées en entier à chaque modification, donc gardées avec le restaurant.
-- types_table : [{ id, nom, prix, places }] ; vide = un type « Standard » au prix minimum.
-- tranches_reservation : [{ jours, debut, fin }] ; vide = calculées depuis les horaires d'ouverture.
ALTER TABLE restaurants
  ADD COLUMN types_table          jsonb NOT NULL DEFAULT '[]' CHECK (jsonb_typeof(types_table) = 'array'),
  ADD COLUMN tranches_reservation jsonb NOT NULL DEFAULT '[]'
             CHECK (jsonb_typeof(tranches_reservation) = 'array');
