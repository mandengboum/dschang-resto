// Table de relais : quel service possède quelle route de /api/v1.
// Source : tags de packages/contracts/openapi/api-v1.yaml et docs/architecture.md.
// L'ordre compte : la première règle qui correspond gagne.

export type NomService =
  | 'comptes'
  | 'restaurants'
  | 'commandes'
  | 'reservations'
  | 'paiements'
  | 'livraisons'
  | 'notifications'
  | 'avis-rapports';

interface Regle {
  service: NomService;
  motif: RegExp;
}

const SEG = '[^/]+';
const sousRestaurant = (fin: string) => new RegExp(`^/restaurants/${SEG}/(${fin})(/|$)`);

export const REGLES: readonly Regle[] = [
  { service: 'comptes', motif: /^\/(auth|moi|admin\/utilisateurs)(\/|$)/ },
  // Sous-ressources d'un restaurant possédées par d'autres services (avant la règle générale).
  { service: 'commandes', motif: sousRestaurant('commandes') },
  { service: 'reservations', motif: sousRestaurant('creneaux|reservations') },
  { service: 'livraisons', motif: sousRestaurant('livreurs|collaborations') },
  {
    service: 'avis-rapports',
    motif: sousRestaurant('avis|commentaires|notes-livreurs|statistiques|rapport\\.pdf'),
  },
  // Notes données aux livreurs : tenues par Avis, avant la règle générale de Livraisons.
  { service: 'avis-rapports', motif: new RegExp(`^/(courses/${SEG}/note|livreurs/moi/notes)$`) },
  { service: 'livraisons', motif: new RegExp(`^/commandes/${SEG}/(course|reclamation)$`) },
  { service: 'commandes', motif: /^\/(commandes|bons|admin\/commandes)(\/|$)/ },
  { service: 'reservations', motif: /^\/reservations(\/|$)/ },
  { service: 'paiements', motif: /^\/paiements(\/|$)/ },
  {
    service: 'livraisons',
    motif:
      /^\/(livreurs|collaborations|courses|avertissements|admin\/(livreurs|reclamations|avertissements))(\/|$)/,
  },
  { service: 'notifications', motif: /^\/(appareils|notifications|admin\/annonces)(\/|$)/ },
  {
    service: 'avis-rapports',
    motif:
      /^\/(avis|commentaires|signalements|notes-livreurs|admin\/(avis|commentaires|notes-livreurs|statistiques|rapport\.pdf))(\/|$)/,
  },
  {
    service: 'restaurants',
    motif: /^\/(restaurants|categories|recherche|images|videos|admin\/restaurants)(\/|$)/,
  },
];

// Routes sans jeton (`security: []` dans le contrat OpenAPI).
const PUBLIQUES: ReadonlyArray<[string, RegExp]> = [
  [
    'POST',
    /^\/auth\/(otp\/demande|otp\/verification|email\/demande|email\/verification|google|inscription|connexion|rafraichir|deconnexion)$/,
  ],
  ['GET', /^\/categories$/],
  ['GET', /^\/restaurants$/],
  ['GET', new RegExp(`^/restaurants/(?!mes-restaurants$)${SEG}$`)],
  ['GET', /^\/recherche\/plats$/],
  // Photos des restaurants, des plats et des profils (le service vérifie lui-même les images privées).
  ['GET', new RegExp(`^/images/${SEG}$`)],
  ['GET', new RegExp(`^/videos/${SEG}$`)],
  ['GET', new RegExp(`^/restaurants/${SEG}/creneaux$`)],
  ['GET', new RegExp(`^/restaurants/${SEG}/(avis|commentaires)$`)],
  ['POST', new RegExp(`^/paiements/notifications/${SEG}$`)],
  // CamPay envoie son rappel en GET (paramètres d'URL signés) : même route, sans jeton.
  ['GET', new RegExp(`^/paiements/notifications/${SEG}$`)],
];

// Lectures publiques dont la réponse dépend du lecteur (son avis, ses « J'aime », le droit d'écrire).
const PERSONNELLES = new RegExp(`^/restaurants/${SEG}/(avis|commentaires)$`);

/** Un jeton expiré y répond 401, pour que l'app le renouvelle au lieu de passer pour un inconnu. */
export function refuseJetonPerime(methode: string, chemin: string): boolean {
  return methode === 'GET' && PERSONNELLES.test(chemin);
}

// Envois de fichiers : le délai du relais compte aussi le temps d'envoi, long sur un réseau mobile.
const ENVOI_FICHIER = /^\/(images|videos)$/;

export function estEnvoiFichier(methode: string, chemin: string): boolean {
  return methode === 'POST' && ENVOI_FICHIER.test(chemin);
}

// Flux temps réel servis par la passerelle elle-même (NATS → SSE), pas relayés.
export const FLUX_SSE = [
  new RegExp(`^/courses/${SEG}/flux$`),
  new RegExp(`^/restaurants/${SEG}/commandes/flux$`),
  new RegExp(`^/commandes/${SEG}/flux$`),
];

// Routes du contrat pas encore servies : 404 ROUTE_INCONNUE au lieu d'un relais.
export const PAS_ENCORE_SERVIES: RegExp[] = [];

export function trouverService(chemin: string): NomService | undefined {
  return REGLES.find((r) => r.motif.test(chemin))?.service;
}

export function estPublique(methode: string, chemin: string): boolean {
  return PUBLIQUES.some(([m, motif]) => m === methode && motif.test(chemin));
}

const PORTS: Record<NomService, number> = {
  comptes: 3001,
  restaurants: 3002,
  commandes: 3003,
  reservations: 3004,
  paiements: 3005,
  livraisons: 3006,
  notifications: 3007,
  'avis-rapports': 3008,
};

// URL interne d'un service : variable COMPTES_URL, RESTAURANTS_URL… sinon localhost:300x.
export function urlService(service: NomService, env = process.env): string {
  return (
    env[`${service.toUpperCase().replace('-', '_')}_URL`] ?? `http://localhost:${PORTS[service]}`
  );
}
