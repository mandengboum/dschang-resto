-- Données de référence : quartiers de Dschang et types de cuisine (FR/EN).
INSERT INTO quartiers (code, libelle_fr, libelle_en, ordre) VALUES
  ('centre-ville', 'Centre-ville', 'Town centre', 1),
  ('marche-a', 'Marché A', 'Market A', 2),
  ('foto', 'Foto', 'Foto', 3),
  ('keleng', 'Keleng', 'Keleng', 4),
  ('tsinkop', 'Tsinkop', 'Tsinkop', 5),
  ('ngui', 'Ngui', 'Ngui', 6),
  ('paid-ground', 'Paid Ground', 'Paid Ground', 7),
  ('fiankop', 'Fiankop', 'Fiankop', 8),
  ('siteu', 'Siteu', 'Siteu', 9),
  ('toutsang', 'Toutsang', 'Toutsang', 10),
  ('haoussa', 'Quartier Haoussa', 'Hausa quarter', 11),
  ('campus', 'Campus universitaire', 'University campus', 12),
  ('ngouala', 'Ngouala', 'Ngouala', 13)
ON CONFLICT (code) DO NOTHING;

INSERT INTO cuisines (code, libelle_fr, libelle_en, ordre) VALUES
  ('camerounaise', 'Camerounaise', 'Cameroonian', 1),
  ('africaine', 'Africaine', 'African', 2),
  ('grillades', 'Grillades et braisés', 'Grills', 3),
  ('fast-food', 'Restauration rapide', 'Fast food', 4),
  ('pizza', 'Pizzas', 'Pizza', 5),
  ('patisserie', 'Pâtisserie et boulangerie', 'Bakery and pastries', 6),
  ('cafe', 'Café et snacks', 'Café and snacks', 7),
  ('vegetarienne', 'Végétarienne', 'Vegetarian', 8),
  ('internationale', 'Internationale', 'International', 9)
ON CONFLICT (code) DO NOTHING;
