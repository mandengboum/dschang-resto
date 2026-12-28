import type { ErreurInterne, RequetesInternes, SujetRequete } from '@resto/contracts';
import { ErreurMetier } from '../commun/erreurs.js';
import { estUuid, type RestaurantsService } from '../restaurants/restaurants.service.js';

type Sujet = Extract<SujetRequete, `restaurants.${string}`>;
type Gestionnaire<S extends Sujet> = (
  r: RequetesInternes[S]['requete'],
) => Promise<RequetesInternes[S]['reponse']>;

export const SUJETS_REQUETES: readonly Sujet[] = [
  'restaurants.carte.verifier',
  'restaurants.restaurant.proprietaire',
  'restaurants.reservation.config',
  'restaurants.restaurant.resume',
  'restaurants.utilisateur.restaurants',
  'restaurants.image.lire',
];

/** Réponses aux requêtes request/reply des autres services, indépendantes du transport. */
export function gestionnaires(service: RestaurantsService): { [S in Sujet]: Gestionnaire<S> } {
  return {
    'restaurants.carte.verifier': (r) =>
      service.verifierCarte(r.restaurantId, Array.isArray(r.platIds) ? r.platIds : []),
    'restaurants.restaurant.proprietaire': async (r) =>
      estUuid(r.utilisateurId)
        ? service.estProprietaire(r.restaurantId, r.utilisateurId)
        : { proprietaire: false },
    'restaurants.reservation.config': (r) => service.configReservation(r.restaurantId),
    'restaurants.restaurant.resume': (r) => service.resumeInterne(r.restaurantId),
    'restaurants.utilisateur.restaurants': async (r) => {
      if (!estUuid(r.utilisateurId)) throw new ErreurMetier('VALIDATION', 400);
      return service.restaurantsDe(r.utilisateurId);
    },
    'restaurants.image.lire': (r) => service.lireImageInterne(r.imageId, r.debut),
  };
}

/** Les identifiants sont enregistrés en minuscules. */
const enMinuscules = (requete: object) =>
  Object.fromEntries(
    Object.entries(requete).map(([cle, v]) => [
      cle,
      typeof v === 'string' ? v.toLowerCase() : (v as unknown),
    ]),
  );

export async function repondre<S extends Sujet>(
  service: RestaurantsService,
  sujet: S,
  requete: unknown,
): Promise<RequetesInternes[S]['reponse'] | ErreurInterne> {
  try {
    if (typeof requete !== 'object' || requete === null) throw new ErreurMetier('VALIDATION', 400);
    return await gestionnaires(service)[sujet](
      enMinuscules(requete) as RequetesInternes[S]['requete'],
    );
  } catch (e) {
    if (e instanceof ErreurMetier) return { erreur: { code: e.code } };
    return { erreur: { code: 'ERREUR_INTERNE', message: (e as Error).message } };
  }
}
