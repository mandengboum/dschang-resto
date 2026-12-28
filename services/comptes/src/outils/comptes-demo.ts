import type { Role } from '@resto/contracts';

// Comptes de démo (valeurs de TEST uniquement, publiées dans le README).
// L'id du restaurateur est celui du propriétaire des 5 restaurants de démo du service Restaurants.
export const COMPTES_DEMO: ReadonlyArray<{
  id: string;
  nom: string;
  email: string;
  telephone: string;
  motDePasse: string;
  roles: Role[];
}> = [
  {
    id: '00000000-0000-4000-8000-000000000101',
    nom: 'Restaurateur démo',
    email: 'restaurateur.demo@dschang-resto.test',
    telephone: '+237690000101',
    motDePasse: 'demo-restaurateur-2026',
    roles: ['client', 'restaurateur'],
  },
  {
    id: '00000000-0000-4000-8000-000000000102',
    nom: 'Admin démo',
    email: 'admin.demo@dschang-resto.test',
    telephone: '+237690000102',
    motDePasse: 'demo-admin-2026',
    roles: ['client', 'admin'],
  },
  {
    id: '00000000-0000-4000-8000-000000000103',
    nom: 'Client démo',
    email: 'client.demo@dschang-resto.test',
    telephone: '+237690000103',
    motDePasse: 'demo-client-2026',
    roles: ['client'],
  },
];
