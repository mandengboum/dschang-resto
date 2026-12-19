-- Restaurants de démo (sprint 1), chargés au démarrage si SEED_DEMO=true. Idempotent.
-- Propriétaire de démo commun : 00000000-0000-4000-8000-000000000101 (compte restaurateur de démo).
INSERT INTO restaurants (id, proprietaire_id, nom, description, adresse, quartier, telephone, photos,
  position_lat, position_lng, statut, livraison, emporter, reservation, frais_livraison, zone_livraison,
  places_par_creneau, duree_creneau_minutes, delai_preparation_minutes) VALUES
  ('10000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000101',
   'Chez Mama Ndolé', 'Cuisine camerounaise familiale, ndolé et eru tous les jours.',
   'Rue du Marché A, en face de la pharmacie', 'marche-a', '+237670000001',
   ARRAY['https://picsum.photos/seed/mama-ndole/800/600'], 5.4469, 10.0533,
   'valide', true, true, true, 500, ARRAY['marche-a','centre-ville','foto','keleng'], 20, 60, 25),
  ('10000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000101',
   'Le Braisé de Foto', 'Poisson et poulet braisés au feu de bois.',
   'Carrefour Foto', 'foto', '+237670000002',
   ARRAY['https://picsum.photos/seed/braise-foto/800/600'], 5.4521, 10.0611,
   'valide', true, true, false, 700, ARRAY[]::text[], 0, 60, 30),
  ('10000000-0000-4000-8000-000000000003', '00000000-0000-4000-8000-000000000101',
   'Campus Express', 'Restauration rapide pour les étudiants, ouvert tard.',
   'Entrée principale de l''université', 'campus', '+237670000003',
   ARRAY['https://picsum.photos/seed/campus-express/800/600'], 5.4405, 10.0702,
   'valide', true, true, false, 300, ARRAY['campus','ngui'], 0, 60, 15),
  ('10000000-0000-4000-8000-000000000004', '00000000-0000-4000-8000-000000000101',
   'La Terrasse de Keleng', 'Cuisine africaine et internationale, salle et terrasse.',
   'Montée de Keleng', 'keleng', '+237670000004',
   ARRAY['https://picsum.photos/seed/terrasse-keleng/800/600'], 5.4488, 10.0489,
   'valide', false, true, true, 0, ARRAY[]::text[], 30, 90, 30),
  ('10000000-0000-4000-8000-000000000005', '00000000-0000-4000-8000-000000000101',
   'Boulangerie du Centre', 'Pain, viennoiseries, beignets et café.',
   'Avenue principale, centre-ville', 'centre-ville', '+237670000005',
   ARRAY['https://picsum.photos/seed/boulangerie-centre/800/600'], 5.4460, 10.0550,
   'valide', false, true, false, 0, ARRAY[]::text[], 0, 60, 10)
ON CONFLICT (id) DO NOTHING;

INSERT INTO restaurant_cuisines (restaurant_id, cuisine) VALUES
  ('10000000-0000-4000-8000-000000000001', 'camerounaise'),
  ('10000000-0000-4000-8000-000000000001', 'africaine'),
  ('10000000-0000-4000-8000-000000000002', 'grillades'),
  ('10000000-0000-4000-8000-000000000002', 'camerounaise'),
  ('10000000-0000-4000-8000-000000000003', 'fast-food'),
  ('10000000-0000-4000-8000-000000000003', 'pizza'),
  ('10000000-0000-4000-8000-000000000004', 'africaine'),
  ('10000000-0000-4000-8000-000000000004', 'internationale'),
  ('10000000-0000-4000-8000-000000000005', 'patisserie'),
  ('10000000-0000-4000-8000-000000000005', 'cafe')
ON CONFLICT DO NOTHING;

-- Horaires (jour ISO 1 = lundi). Campus Express ferme à 2 h du matin.
INSERT INTO horaires (restaurant_id, jour, ouverture, fermeture)
SELECT r.id, j, o::time, f::time
FROM (VALUES
  ('10000000-0000-4000-8000-000000000001'::uuid, '08:00', '22:00'),
  ('10000000-0000-4000-8000-000000000002'::uuid, '11:00', '23:30'),
  ('10000000-0000-4000-8000-000000000003'::uuid, '18:00', '02:00'),
  ('10000000-0000-4000-8000-000000000004'::uuid, '11:30', '15:00'),
  ('10000000-0000-4000-8000-000000000004'::uuid, '18:30', '23:00'),
  ('10000000-0000-4000-8000-000000000005'::uuid, '06:00', '20:00')
) AS r(id, o, f)
CROSS JOIN generate_series(1, 7) AS j
WHERE NOT EXISTS (SELECT 1 FROM horaires h WHERE h.restaurant_id = r.id);

INSERT INTO plats (id, restaurant_id, nom, description, categorie, prix, photo_url, disponible) VALUES
  -- Chez Mama Ndolé
  ('20000000-0000-4000-8000-000000000101', '10000000-0000-4000-8000-000000000001', 'Ndolé crevettes', 'Ndolé aux crevettes et viande, servi avec plantain mûr ou miondo.', 'plat', 2500, 'https://picsum.photos/seed/ndole/600/400', true),
  ('20000000-0000-4000-8000-000000000102', '10000000-0000-4000-8000-000000000001', 'Ndolé viande', 'Ndolé à la viande de bœuf, plantain ou bâton de manioc.', 'plat', 2000, 'https://picsum.photos/seed/ndole-viande/600/400', true),
  ('20000000-0000-4000-8000-000000000103', '10000000-0000-4000-8000-000000000001', 'Eru et water fufu', 'Eru aux peaux de bœuf et poisson fumé.', 'plat', 2000, 'https://picsum.photos/seed/eru/600/400', true),
  ('20000000-0000-4000-8000-000000000104', '10000000-0000-4000-8000-000000000001', 'Taro sauce jaune', 'Achu et sauce jaune, spécialité de l''Ouest.', 'plat', 2500, 'https://picsum.photos/seed/taro/600/400', true),
  ('20000000-0000-4000-8000-000000000105', '10000000-0000-4000-8000-000000000001', 'Koki', 'Gâteau de haricots cuit à la vapeur.', 'entree', 1000, NULL, true),
  ('20000000-0000-4000-8000-000000000106', '10000000-0000-4000-8000-000000000001', 'Jus de foléré', 'Jus d''hibiscus maison.', 'boisson', 500, NULL, true),
  -- Le Braisé de Foto
  ('20000000-0000-4000-8000-000000000201', '10000000-0000-4000-8000-000000000002', 'Poisson braisé (bar)', 'Bar braisé, bâton de manioc ou frites de plantain.', 'plat', 4000, 'https://picsum.photos/seed/poisson-braise/600/400', true),
  ('20000000-0000-4000-8000-000000000202', '10000000-0000-4000-8000-000000000002', 'Poulet braisé', 'Demi-poulet braisé, sauce pimentée.', 'plat', 3500, 'https://picsum.photos/seed/poulet-braise/600/400', true),
  ('20000000-0000-4000-8000-000000000203', '10000000-0000-4000-8000-000000000002', 'Soya de bœuf', 'Brochettes de bœuf épicées.', 'entree', 1000, NULL, true),
  ('20000000-0000-4000-8000-000000000204', '10000000-0000-4000-8000-000000000002', 'Ndolé accompagnement', 'Petite portion de ndolé en accompagnement.', 'entree', 1000, NULL, false),
  ('20000000-0000-4000-8000-000000000205', '10000000-0000-4000-8000-000000000002', 'Jus de gingembre', 'Gingembre et citron, maison.', 'boisson', 500, NULL, true),
  -- Campus Express
  ('20000000-0000-4000-8000-000000000301', '10000000-0000-4000-8000-000000000003', 'Burger maison', 'Steak haché, frites.', 'plat', 2000, 'https://picsum.photos/seed/burger/600/400', true),
  ('20000000-0000-4000-8000-000000000302', '10000000-0000-4000-8000-000000000003', 'Pizza margherita', 'Tomate, fromage, basilic.', 'plat', 3000, 'https://picsum.photos/seed/pizza/600/400', true),
  ('20000000-0000-4000-8000-000000000303', '10000000-0000-4000-8000-000000000003', 'Shawarma poulet', 'Galette, poulet, crudités.', 'plat', 1500, NULL, true),
  ('20000000-0000-4000-8000-000000000304', '10000000-0000-4000-8000-000000000003', 'Omelette spaghetti', 'Le classique étudiant.', 'plat', 800, NULL, true),
  ('20000000-0000-4000-8000-000000000305', '10000000-0000-4000-8000-000000000003', 'Eau minérale 1,5 L', NULL, 'boisson', 500, NULL, true),
  -- La Terrasse de Keleng
  ('20000000-0000-4000-8000-000000000401', '10000000-0000-4000-8000-000000000004', 'Poulet DG', 'Poulet, plantains mûrs et légumes.', 'plat', 4500, 'https://picsum.photos/seed/poulet-dg/600/400', true),
  ('20000000-0000-4000-8000-000000000402', '10000000-0000-4000-8000-000000000004', 'Mbongo tchobi', 'Poisson à la sauce noire.', 'plat', 4000, NULL, true),
  ('20000000-0000-4000-8000-000000000403', '10000000-0000-4000-8000-000000000004', 'Salade composée', 'Avocat, tomate, œuf.', 'entree', 1500, NULL, true),
  ('20000000-0000-4000-8000-000000000404', '10000000-0000-4000-8000-000000000004', 'Salade de fruits', 'Ananas, papaye, mangue de saison.', 'dessert', 1000, NULL, true),
  ('20000000-0000-4000-8000-000000000405', '10000000-0000-4000-8000-000000000004', 'Ndolé du dimanche', 'Ndolé crevettes, le dimanche midi.', 'plat', 3500, NULL, true),
  -- Boulangerie du Centre
  ('20000000-0000-4000-8000-000000000501', '10000000-0000-4000-8000-000000000005', 'Beignets haricots bouillie', 'Beignets, haricots et bouillie de maïs.', 'plat', 700, 'https://picsum.photos/seed/bhb/600/400', true),
  ('20000000-0000-4000-8000-000000000502', '10000000-0000-4000-8000-000000000005', 'Croissant', NULL, 'dessert', 300, NULL, true),
  ('20000000-0000-4000-8000-000000000503', '10000000-0000-4000-8000-000000000005', 'Pain chargé omelette', 'Baguette, omelette et avocat.', 'plat', 600, NULL, true),
  ('20000000-0000-4000-8000-000000000504', '10000000-0000-4000-8000-000000000005', 'Café au lait', NULL, 'boisson', 400, NULL, true)
ON CONFLICT (id) DO NOTHING;
