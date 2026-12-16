import type { Plage } from './horaires.js';

/** Saisie d'un restaurant après validation (champs absents = non modifiés). */
export interface SaisieRestaurant {
  nom?: string;
  description?: string | null;
  adresse?: string;
  quartier?: string;
  telephone?: string;
  cuisines?: string[];
  photos?: string[];
  horaires?: Plage[];
  services?: SaisieServices;
  position?: { lat: number; lng: number } | null;
}

export interface SaisieServices {
  livraison?: boolean;
  emporter?: boolean;
  reservation?: boolean;
  fraisLivraison?: number;
  zoneLivraison?: string[];
  placesParCreneau?: number;
  dureeCreneauMinutes?: number;
  delaiPreparationMinutes?: number;
}

export const CATEGORIES_PLAT = ['entree', 'plat', 'boisson', 'dessert'] as const;
export type CategoriePlat = (typeof CATEGORIES_PLAT)[number];

export interface SaisiePlat {
  nom?: string;
  description?: string | null;
  categorie?: CategoriePlat;
  prix?: number;
  photoUrl?: string | null;
  disponible?: boolean;
}

export type Resultat<T> = { ok: true; valeur: T } | { ok: false; erreurs: Record<string, string> };

const TELEPHONE = /^\+237[0-9]{9}$/;
const HEURE = /^([01][0-9]|2[0-3]):[0-5][0-9]$/;
const DUREES = [30, 60, 90, 120];

/** Petit collecteur : chaque règle note `champ → code` en cas d'erreur. */
class Verificateur {
  readonly erreurs: Record<string, string> = {};
  constructor(private readonly corps: Record<string, unknown>) {}

  private noter(champ: string, code: string) {
    this.erreurs[champ] ??= code;
    return undefined;
  }

  texte(champ: string, opts: { requis?: boolean; max: number; nullable?: boolean }) {
    const v = this.corps[champ];
    if (v === undefined) return opts.requis ? this.noter(champ, 'REQUIS') : undefined;
    if (v === null && opts.nullable) return null;
    if (typeof v !== 'string') return this.noter(champ, 'TEXTE_ATTENDU');
    const t = v.trim();
    if (!t) return opts.nullable ? null : this.noter(champ, 'REQUIS');
    if (t.length > opts.max) return this.noter(champ, 'TROP_LONG');
    return t;
  }

  url(champ: string, valeur: unknown): string | undefined {
    if (typeof valeur !== 'string') return this.noter(champ, 'URL_ATTENDUE');
    try {
      const u = new URL(valeur);
      if (u.protocol !== 'https:' && u.protocol !== 'http:')
        return this.noter(champ, 'URL_ATTENDUE');
      return valeur;
    } catch {
      return this.noter(champ, 'URL_ATTENDUE');
    }
  }

  entier(champ: string, valeur: unknown, min: number): number | undefined {
    if (typeof valeur !== 'number' || !Number.isInteger(valeur))
      return this.noter(champ, 'ENTIER_ATTENDU');
    if (valeur < min) return this.noter(champ, 'TROP_PETIT');
    return valeur;
  }

  booleen(champ: string, valeur: unknown): boolean | undefined {
    if (typeof valeur !== 'boolean') return this.noter(champ, 'BOOLEEN_ATTENDU');
    return valeur;
  }

  listeTextes(champ: string, valeur: unknown, max: number): string[] | undefined {
    if (!Array.isArray(valeur)) return this.noter(champ, 'LISTE_ATTENDUE');
    if (valeur.length > max) return this.noter(champ, 'TROP_LONG');
    if (!valeur.every((x) => typeof x === 'string' && x.trim()))
      return this.noter(champ, 'TEXTE_ATTENDU');
    return [...new Set(valeur.map((x: string) => x.trim()))];
  }

  ko(champ: string, code: string) {
    return this.noter(champ, code);
  }
}

const estObjet = (v: unknown): v is Record<string, unknown> =>
  typeof v === 'object' && v !== null && !Array.isArray(v);

export function validerRestaurant(corps: unknown, creation: boolean): Resultat<SaisieRestaurant> {
  if (!estObjet(corps)) return { ok: false, erreurs: { corps: 'OBJET_ATTENDU' } };
  const v = new Verificateur(corps);
  const s: SaisieRestaurant = {};

  s.nom = v.texte('nom', { requis: creation, max: 120 }) as string | undefined;
  const description = v.texte('description', { max: 2000, nullable: true });
  if (description !== undefined) s.description = description;
  s.adresse = v.texte('adresse', { requis: creation, max: 300 }) as string | undefined;
  s.quartier = v.texte('quartier', { requis: creation, max: 60 }) as string | undefined;

  if (corps.telephone === undefined) {
    if (creation) v.ko('telephone', 'REQUIS');
  } else if (typeof corps.telephone !== 'string' || !TELEPHONE.test(corps.telephone)) {
    v.ko('telephone', 'FORMAT_TELEPHONE');
  } else s.telephone = corps.telephone;

  if (corps.cuisines === undefined) {
    if (creation) v.ko('cuisines', 'REQUIS');
  } else {
    const c = v.listeTextes('cuisines', corps.cuisines, 10);
    if (c && c.length === 0) v.ko('cuisines', 'REQUIS');
    else s.cuisines = c;
  }

  if (corps.photos !== undefined) {
    if (!Array.isArray(corps.photos) || corps.photos.length > 10) v.ko('photos', 'LISTE_ATTENDUE');
    else {
      const photos = corps.photos.map((p) => v.url('photos', p));
      if (photos.every((p): p is string => !!p)) s.photos = photos;
    }
  }

  if (corps.horaires !== undefined) s.horaires = validerHoraires(v, corps.horaires);

  if (corps.services !== undefined) {
    if (!estObjet(corps.services)) v.ko('services', 'OBJET_ATTENDU');
    else s.services = validerServices(v, corps.services);
  }

  if (corps.position !== undefined) {
    const p = corps.position;
    if (p === null) s.position = null;
    else if (
      !estObjet(p) ||
      typeof p.lat !== 'number' ||
      typeof p.lng !== 'number' ||
      Math.abs(p.lat) > 90 ||
      Math.abs(p.lng) > 180
    )
      v.ko('position', 'POSITION_INVALIDE');
    else s.position = { lat: p.lat, lng: p.lng };
  }

  return Object.keys(v.erreurs).length
    ? { ok: false, erreurs: v.erreurs }
    : { ok: true, valeur: s };
}

function validerHoraires(v: Verificateur, valeur: unknown): Plage[] | undefined {
  if (!Array.isArray(valeur) || valeur.length > 50) return v.ko('horaires', 'LISTE_ATTENDUE');
  const plages: Plage[] = [];
  for (const [i, h] of valeur.entries()) {
    if (
      !estObjet(h) ||
      !Number.isInteger(h.jour) ||
      (h.jour as number) < 1 ||
      (h.jour as number) > 7 ||
      typeof h.ouverture !== 'string' ||
      typeof h.fermeture !== 'string' ||
      !HEURE.test(h.ouverture) ||
      !HEURE.test(h.fermeture) ||
      h.ouverture === h.fermeture
    )
      return v.ko(`horaires[${i}]`, 'HORAIRE_INVALIDE');
    plages.push({ jour: h.jour as number, ouverture: h.ouverture, fermeture: h.fermeture });
  }
  return plages;
}

function validerServices(v: Verificateur, s: Record<string, unknown>): SaisieServices {
  const r: SaisieServices = {};
  for (const champ of ['livraison', 'emporter', 'reservation'] as const) {
    if (s[champ] !== undefined) r[champ] = v.booleen(`services.${champ}`, s[champ]);
  }
  if (s.fraisLivraison !== undefined)
    r.fraisLivraison = v.entier('services.fraisLivraison', s.fraisLivraison, 0);
  if (s.zoneLivraison !== undefined)
    r.zoneLivraison = v.listeTextes('services.zoneLivraison', s.zoneLivraison, 50);
  if (s.placesParCreneau !== undefined)
    r.placesParCreneau = v.entier('services.placesParCreneau', s.placesParCreneau, 0);
  if (s.dureeCreneauMinutes !== undefined) {
    if (!DUREES.includes(s.dureeCreneauMinutes as number))
      v.ko('services.dureeCreneauMinutes', 'VALEUR_NON_PERMISE');
    else r.dureeCreneauMinutes = s.dureeCreneauMinutes as number;
  }
  if (s.delaiPreparationMinutes !== undefined)
    r.delaiPreparationMinutes = v.entier(
      'services.delaiPreparationMinutes',
      s.delaiPreparationMinutes,
      5,
    );
  return r;
}

export function validerPlat(corps: unknown, creation: boolean): Resultat<SaisiePlat> {
  if (!estObjet(corps)) return { ok: false, erreurs: { corps: 'OBJET_ATTENDU' } };
  const v = new Verificateur(corps);
  const p: SaisiePlat = {};
  p.nom = v.texte('nom', { requis: creation, max: 120 }) as string | undefined;
  const description = v.texte('description', { max: 1000, nullable: true });
  if (description !== undefined) p.description = description;
  if (corps.categorie !== undefined) {
    if (!CATEGORIES_PLAT.includes(corps.categorie as CategoriePlat))
      v.ko('categorie', 'VALEUR_NON_PERMISE');
    else p.categorie = corps.categorie as CategoriePlat;
  }
  if (corps.prix === undefined) {
    if (creation) v.ko('prix', 'REQUIS');
  } else p.prix = v.entier('prix', corps.prix, 0);
  if (corps.photoUrl !== undefined)
    p.photoUrl = corps.photoUrl === null ? null : v.url('photoUrl', corps.photoUrl);
  if (corps.disponible !== undefined) p.disponible = v.booleen('disponible', corps.disponible);
  return Object.keys(v.erreurs).length
    ? { ok: false, erreurs: v.erreurs }
    : { ok: true, valeur: p };
}
