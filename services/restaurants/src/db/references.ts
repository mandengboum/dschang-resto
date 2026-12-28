import type { Acces } from '@resto/base-mongo';
import { normaliser } from '../domaine/recherche.js';
import type { DocCuisine, DocQuartier } from './collections.js';

type Libelle = [code: string, fr: string, en: string];

/** Quartiers de Dschang, dans l'ordre d'affichage. */
const QUARTIERS: Libelle[] = [
  ['centre-ville', 'Centre-ville', 'Town centre'],
  ['marche-a', 'Marché A', 'Market A'],
  ['foto', 'Foto', 'Foto'],
  ['keleng', 'Keleng', 'Keleng'],
  ['tsinkop', 'Tsinkop', 'Tsinkop'],
  ['ngui', 'Ngui', 'Ngui'],
  ['paid-ground', 'Paid Ground', 'Paid Ground'],
  ['fiankop', 'Fiankop', 'Fiankop'],
  ['siteu', 'Siteu', 'Siteu'],
  ['toutsang', 'Toutsang', 'Toutsang'],
  ['haoussa', 'Quartier Haoussa', 'Hausa quarter'],
  ['campus', 'Campus universitaire', 'University campus'],
  ['ngouala', 'Ngouala', 'Ngouala'],
];

/** Types de cuisine fournis par la plateforme, dans l'ordre d'affichage. */
const CUISINES: Libelle[] = [
  ['camerounaise', 'Camerounaise', 'Cameroonian'],
  ['africaine', 'Africaine', 'African'],
  ['grillades', 'Grillades et braisés', 'Grills'],
  ['fast-food', 'Restauration rapide', 'Fast food'],
  ['pizza', 'Pizzas', 'Pizza'],
  ['patisserie', 'Pâtisserie et boulangerie', 'Bakery and pastries'],
  ['cafe', 'Café et snacks', 'Café and snacks'],
  ['vegetarienne', 'Végétarienne', 'Vegetarian'],
  ['internationale', 'Internationale', 'International'],
];

/** Ajoute les quartiers et types de cuisine qui manquent, sans toucher aux autres. */
export async function chargerReferences(a: Acces): Promise<void> {
  const quartiers = a.col<DocQuartier>('quartiers');
  const cuisines = a.col<DocCuisine>('cuisines');
  const connus = new Set((await quartiers.trouver({})).map((q) => q._id));
  const connues = new Set((await cuisines.trouver({ cree_par: null })).map((c) => c._id));
  for (const [i, [code, fr, en]] of QUARTIERS.entries())
    if (!connus.has(code))
      await quartiers.insererSiAbsent({ _id: code, libelle_fr: fr, libelle_en: en, ordre: i + 1 });
  for (const [i, [code, fr, en]] of CUISINES.entries())
    if (!connues.has(code))
      await cuisines.insererSiAbsent({
        _id: code,
        libelle_fr: fr,
        libelle_en: en,
        fr_normalise: normaliser(fr),
        en_normalise: normaliser(en),
        ordre: i + 1,
        cree_par: null,
      });
}
