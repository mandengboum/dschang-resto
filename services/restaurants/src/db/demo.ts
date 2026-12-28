import type { Acces } from '@resto/base-mongo';
import type { Plage } from '../domaine/horaires.js';
import { normaliser } from '../domaine/recherche.js';
import { RESTAURANT_VIDE, type DocPlat, type DocRestaurant } from './collections.js';

// Restaurants de démo, chargés au démarrage si SEED_DEMO=true.

/** Compte restaurateur de démo, propriétaire de tous ces restaurants. */
const PROPRIETAIRE = '00000000-0000-4000-8000-000000000101';
const idRestaurant = (n: number) => `10000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const idPlat = (n: number) => `20000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const photo = (nom: string, taille: string) => `https://picsum.photos/seed/${nom}/${taille}`;

/** Mêmes plages tous les jours. */
const tousLesJours = (...plages: [ouverture: string, fermeture: string][]): Plage[] =>
  [1, 2, 3, 4, 5, 6, 7].flatMap((jour) =>
    plages.map(([ouverture, fermeture]) => ({ jour, ouverture, fermeture })),
  );

type Fiche = Pick<
  DocRestaurant,
  | 'nom'
  | 'description'
  | 'adresse'
  | 'quartier'
  | 'cuisines'
  | 'horaires'
  | 'position_lat'
  | 'position_lng'
  | 'delai_preparation_minutes'
> &
  Partial<DocRestaurant> & { photo: string };

const RESTAURANTS: Fiche[] = [
  {
    nom: 'Chez Mama Ndolé',
    description: 'Cuisine camerounaise familiale, ndolé et eru tous les jours.',
    adresse: 'Rue du Marché A, en face de la pharmacie',
    quartier: 'marche-a',
    photo: 'mama-ndole',
    position_lat: 5.4469,
    position_lng: 10.0533,
    cuisines: ['africaine', 'camerounaise'],
    horaires: tousLesJours(['08:00', '22:00']),
    livraison: true,
    reservation: true,
    frais_livraison: 500,
    zone_livraison: ['marche-a', 'centre-ville', 'foto', 'keleng'],
    places_par_creneau: 20,
    delai_preparation_minutes: 25,
  },
  {
    nom: 'Le Braisé de Foto',
    description: 'Poisson et poulet braisés au feu de bois.',
    adresse: 'Carrefour Foto',
    quartier: 'foto',
    photo: 'braise-foto',
    position_lat: 5.4521,
    position_lng: 10.0611,
    cuisines: ['camerounaise', 'grillades'],
    horaires: tousLesJours(['11:00', '23:30']),
    livraison: true,
    frais_livraison: 700,
    delai_preparation_minutes: 30,
  },
  {
    nom: 'Campus Express',
    description: 'Restauration rapide pour les étudiants, ouvert tard.',
    adresse: "Entrée principale de l'université",
    quartier: 'campus',
    photo: 'campus-express',
    position_lat: 5.4405,
    position_lng: 10.0702,
    cuisines: ['fast-food', 'pizza'],
    // Ferme à 2 h du matin.
    horaires: tousLesJours(['18:00', '02:00']),
    livraison: true,
    frais_livraison: 300,
    zone_livraison: ['campus', 'ngui'],
    delai_preparation_minutes: 15,
  },
  {
    nom: 'La Terrasse de Keleng',
    description: 'Cuisine africaine et internationale, salle et terrasse.',
    adresse: 'Montée de Keleng',
    quartier: 'keleng',
    photo: 'terrasse-keleng',
    position_lat: 5.4488,
    position_lng: 10.0489,
    cuisines: ['africaine', 'internationale'],
    horaires: tousLesJours(['11:30', '15:00'], ['18:30', '23:00']),
    reservation: true,
    places_par_creneau: 30,
    duree_creneau_minutes: 90,
    delai_preparation_minutes: 30,
  },
  {
    nom: 'Boulangerie du Centre',
    description: 'Pain, viennoiseries, beignets et café.',
    adresse: 'Avenue principale, centre-ville',
    quartier: 'centre-ville',
    photo: 'boulangerie-centre',
    position_lat: 5.446,
    position_lng: 10.055,
    cuisines: ['cafe', 'patisserie'],
    horaires: tousLesJours(['06:00', '20:00']),
    delai_preparation_minutes: 10,
  },
];

/** Le premier chiffre du numéro est celui du restaurant. */
type Plat = [
  numero: number,
  nom: string,
  description: string | null,
  categorie: string,
  prix: number,
  photo: string | null,
  disponible?: boolean,
];

const PLATS: Plat[] = [
  // Chez Mama Ndolé
  [
    101,
    'Ndolé crevettes',
    'Ndolé aux crevettes et viande, servi avec plantain mûr ou miondo.',
    'plat',
    2500,
    'ndole',
  ],
  [
    102,
    'Ndolé viande',
    'Ndolé à la viande de bœuf, plantain ou bâton de manioc.',
    'plat',
    2000,
    'ndole-viande',
  ],
  [103, 'Eru et water fufu', 'Eru aux peaux de bœuf et poisson fumé.', 'plat', 2000, 'eru'],
  [104, 'Taro sauce jaune', "Achu et sauce jaune, spécialité de l'Ouest.", 'plat', 2500, 'taro'],
  [105, 'Koki', 'Gâteau de haricots cuit à la vapeur.', 'entree', 1000, null],
  [106, 'Jus de foléré', "Jus d'hibiscus maison.", 'boisson', 500, null],
  // Le Braisé de Foto
  [
    201,
    'Poisson braisé (bar)',
    'Bar braisé, bâton de manioc ou frites de plantain.',
    'plat',
    4000,
    'poisson-braise',
  ],
  [202, 'Poulet braisé', 'Demi-poulet braisé, sauce pimentée.', 'plat', 3500, 'poulet-braise'],
  [203, 'Soya de bœuf', 'Brochettes de bœuf épicées.', 'entree', 1000, null],
  [
    204,
    'Ndolé accompagnement',
    'Petite portion de ndolé en accompagnement.',
    'entree',
    1000,
    null,
    false,
  ],
  [205, 'Jus de gingembre', 'Gingembre et citron, maison.', 'boisson', 500, null],
  // Campus Express
  [301, 'Burger maison', 'Steak haché, frites.', 'plat', 2000, 'burger'],
  [302, 'Pizza margherita', 'Tomate, fromage, basilic.', 'plat', 3000, 'pizza'],
  [303, 'Shawarma poulet', 'Galette, poulet, crudités.', 'plat', 1500, null],
  [304, 'Omelette spaghetti', 'Le classique étudiant.', 'plat', 800, null],
  [305, 'Eau minérale 1,5 L', null, 'boisson', 500, null],
  // La Terrasse de Keleng
  [401, 'Poulet DG', 'Poulet, plantains mûrs et légumes.', 'plat', 4500, 'poulet-dg'],
  [402, 'Mbongo tchobi', 'Poisson à la sauce noire.', 'plat', 4000, null],
  [403, 'Salade composée', 'Avocat, tomate, œuf.', 'entree', 1500, null],
  [404, 'Salade de fruits', 'Ananas, papaye, mangue de saison.', 'dessert', 1000, null],
  [405, 'Ndolé du dimanche', 'Ndolé crevettes, le dimanche midi.', 'plat', 3500, null],
  // Boulangerie du Centre
  [
    501,
    'Beignets haricots bouillie',
    'Beignets, haricots et bouillie de maïs.',
    'plat',
    700,
    'bhb',
  ],
  [502, 'Croissant', null, 'dessert', 300, null],
  [503, 'Pain chargé omelette', 'Baguette, omelette et avocat.', 'plat', 600, null],
  [504, 'Café au lait', null, 'boisson', 400, null],
];

/** Idempotent : un restaurant ou un plat déjà présent est laissé tel quel. */
export async function chargerDemo(tx: Acces): Promise<void> {
  const maintenant = new Date();
  for (const [i, { photo: nomPhoto, ...fiche }] of RESTAURANTS.entries())
    await tx.col<DocRestaurant>('restaurants').insererSiAbsent({
      ...RESTAURANT_VIDE,
      ...fiche,
      _id: idRestaurant(i + 1),
      proprietaire_id: PROPRIETAIRE,
      nom_normalise: normaliser(fiche.nom),
      telephone: `+23767000000${i + 1}`,
      photos: [photo(nomPhoto, '800/600')],
      statut: 'valide',
      emporter: true,
      cree_le: maintenant,
      modifie_le: maintenant,
    });
  for (const [numero, nom, description, categorie, prix, nomPhoto, disponible = true] of PLATS)
    await tx.col<DocPlat>('plats').insererSiAbsent({
      _id: idPlat(numero),
      restaurant_id: idRestaurant(Math.floor(numero / 100)),
      nom,
      nom_normalise: normaliser(nom),
      description,
      categorie,
      prix,
      photo_url: nomPhoto && photo(nomPhoto, '600/400'),
      disponible,
      supprime_le: null,
      cree_le: maintenant,
      modifie_le: maintenant,
    });
}
