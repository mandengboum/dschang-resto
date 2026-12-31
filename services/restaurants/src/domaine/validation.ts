import { randomUUID } from 'node:crypto';
import { PRIX_RESERVATION_MIN, type TrancheReservation, type TypeTable } from '@resto/contracts';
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
  /** Vidéo de présentation, facultative ; `null` la retire. */
  videoId?: string | null;
  horaires?: Plage[];
  services?: SaisieServices;
  position?: { lat: number; lng: number };
  logoUrl?: string | null;
  whatsapp?: string | null;
  email?: string | null;
  responsable?: SaisieResponsable;
  infosLegales?: SaisieInfosLegales;
  encaissement?: SaisieEncaissement | null;
}

/** Personne qui gère le restaurant (réservé au propriétaire et à l'admin). */
export interface SaisieResponsable {
  nom?: string | null;
  fonction?: 'proprietaire' | 'gerant' | null;
  /** Numéro de la carte nationale d'identité (CNI) ou du passeport. */
  numeroCni?: string | null;
}

/** Papiers de l'établissement au Cameroun, facultatifs pour un petit restaurant. */
export interface SaisieInfosLegales {
  /** Numéro d'identifiant unique (NIU) de la DGI, sur la carte de contribuable. */
  niu?: string | null;
  /** Numéro du registre du commerce (RCCM), par exemple RC/DSC/2024/A/123. */
  rccm?: string | null;
}

/** Compte Mobile Money qui reçoit les paiements des clients. */
export interface SaisieEncaissement {
  operateur: 'mtn' | 'orange';
  numero: string;
  titulaire: string;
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
  typesTable?: TypeTable[];
  tranchesReservation?: TrancheReservation[];
}

export const CATEGORIES_PLAT = ['entree', 'plat', 'grillades', 'boisson', 'dessert'] as const;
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
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
/** Image servie par la plateforme (POST /images). */
export const IMAGE_PLATEFORME =
  /^\/api\/v1\/images\/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
/** Vidéo servie par la plateforme (POST /videos) : aucune adresse extérieure n'est acceptée. */
const VIDEO_PLATEFORME =
  /^\/api\/v1\/videos\/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})$/i;
/** NIU : une lettre suivie de 12 chiffres et d'une lettre (format DGI), tolérant aux espaces saisis. */
const NIU = /^[A-Z0-9]{10,20}$/;
const RCCM = /^[A-Z0-9/ -]{6,40}$/i;
/** Pas de NIU, de RCCM ou de CNI à donner : le restaurateur écrit « NA » (ou N, non, néant, aucun, N/A) ; l’admin examine le dossier. */
const SANS_NUMERO = /^(n|non|n\/a|na|n[ée]ant|aucun)$/i;
const CNI = /^[A-Z0-9 -]{5,20}$/i;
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
    if (IMAGE_PLATEFORME.test(valeur)) return valeur;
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

  if (corps.videoUrl !== undefined) {
    if (corps.videoUrl === null || corps.videoUrl === '') s.videoId = null;
    else {
      const m = typeof corps.videoUrl === 'string' ? VIDEO_PLATEFORME.exec(corps.videoUrl) : null;
      if (m) s.videoId = m[1]!.toLowerCase();
      else v.ko('videoUrl', 'URL_ATTENDUE');
    }
  }

  // Sans jours d'ouverture ni position, un restaurant ne peut ni s'inscrire ni être modifié pour
  // les retirer. Les fiches plus anciennes qui ne les ont pas restent modifiables champ par champ.
  if (corps.horaires === undefined) {
    if (creation) v.ko('horaires', 'REQUIS');
  } else s.horaires = validerHoraires(v, corps.horaires);

  if (corps.services !== undefined) {
    if (!estObjet(corps.services)) v.ko('services', 'OBJET_ATTENDU');
    else s.services = validerServices(v, corps.services);
  }

  if (corps.position === undefined || corps.position === null) {
    if (creation || corps.position === null) v.ko('position', 'REQUIS');
  } else {
    const p = corps.position;
    if (
      !estObjet(p) ||
      typeof p.lat !== 'number' ||
      typeof p.lng !== 'number' ||
      Math.abs(p.lat) > 90 ||
      Math.abs(p.lng) > 180
    )
      v.ko('position', 'POSITION_INVALIDE');
    else s.position = { lat: p.lat, lng: p.lng };
  }

  if (corps.logoUrl !== undefined)
    s.logoUrl =
      corps.logoUrl === null || corps.logoUrl === '' ? null : v.url('logoUrl', corps.logoUrl);
  if (corps.whatsapp !== undefined) {
    if (corps.whatsapp === null || corps.whatsapp === '') s.whatsapp = null;
    else if (typeof corps.whatsapp !== 'string' || !TELEPHONE.test(corps.whatsapp))
      v.ko('whatsapp', 'FORMAT_TELEPHONE');
    else s.whatsapp = corps.whatsapp;
  }
  if (corps.email !== undefined) {
    if (corps.email === null || corps.email === '') s.email = null;
    else if (
      typeof corps.email !== 'string' ||
      corps.email.length > 254 ||
      !EMAIL.test(corps.email.trim())
    )
      v.ko('email', 'FORMAT_EMAIL');
    else s.email = corps.email.trim().toLowerCase();
  }
  if (corps.responsable !== undefined) {
    if (!estObjet(corps.responsable)) v.ko('responsable', 'OBJET_ATTENDU');
    else s.responsable = validerResponsable(v, corps.responsable);
  }
  if (corps.infosLegales !== undefined) {
    if (!estObjet(corps.infosLegales)) v.ko('infosLegales', 'OBJET_ATTENDU');
    else s.infosLegales = validerInfosLegales(v, corps.infosLegales);
  }
  if (corps.encaissement !== undefined) {
    if (corps.encaissement === null) s.encaissement = null;
    else if (!estObjet(corps.encaissement)) v.ko('encaissement', 'OBJET_ATTENDU');
    else s.encaissement = validerEncaissement(v, corps.encaissement);
  }

  return Object.keys(v.erreurs).length
    ? { ok: false, erreurs: v.erreurs }
    : { ok: true, valeur: s };
}

/** Texte facultatif d'un sous-objet : absent = inchangé, `null` ou vide = effacé. */
function texteEffacable(
  v: Verificateur,
  champ: string,
  valeur: unknown,
  motif: RegExp,
  max: number,
): string | null | undefined {
  if (valeur === undefined) return undefined;
  if (valeur === null) return null;
  if (typeof valeur !== 'string') return v.ko(champ, 'TEXTE_ATTENDU');
  const t = valeur.trim();
  if (!t) return null;
  if (t.length > max || !motif.test(t)) return v.ko(champ, 'FORMAT_INVALIDE');
  return t;
}

/** Numéro officiel facultatif : comme `texteEffacable`, mais « NA » (et ses variantes) est accepté. */
function numeroOuNA(
  v: Verificateur,
  champ: string,
  valeur: unknown,
  motif: RegExp,
  max: number,
): string | null | undefined {
  if (typeof valeur === 'string' && SANS_NUMERO.test(valeur.trim())) return 'NA';
  const t = texteEffacable(v, champ, valeur, motif, max);
  return t ? t.toUpperCase() : t;
}

function validerResponsable(v: Verificateur, r: Record<string, unknown>): SaisieResponsable {
  const s: SaisieResponsable = {};
  const nom = texteEffacable(v, 'responsable.nom', r.nom, /./, 120);
  if (nom !== undefined) s.nom = nom;
  if (r.fonction !== undefined) {
    if (r.fonction === null) s.fonction = null;
    else if (r.fonction !== 'proprietaire' && r.fonction !== 'gerant')
      v.ko('responsable.fonction', 'VALEUR_NON_PERMISE');
    else s.fonction = r.fonction;
  }
  const cni = numeroOuNA(v, 'responsable.numeroCni', r.numeroCni, CNI, 20);
  if (cni !== undefined) s.numeroCni = cni;
  return s;
}

function validerInfosLegales(v: Verificateur, r: Record<string, unknown>): SaisieInfosLegales {
  const s: SaisieInfosLegales = {};
  const brutNiu = typeof r.niu === 'string' ? r.niu.replace(/\s/g, '').toUpperCase() : r.niu;
  const niu = numeroOuNA(v, 'infosLegales.niu', brutNiu, NIU, 20);
  if (niu !== undefined) s.niu = niu;
  const rccm = numeroOuNA(v, 'infosLegales.rccm', r.rccm, RCCM, 40);
  if (rccm !== undefined) s.rccm = rccm;
  return s;
}

function validerEncaissement(
  v: Verificateur,
  e: Record<string, unknown>,
): SaisieEncaissement | undefined {
  if (e.operateur !== 'mtn' && e.operateur !== 'orange')
    return v.ko('encaissement.operateur', 'VALEUR_NON_PERMISE');
  if (typeof e.numero !== 'string' || !TELEPHONE.test(e.numero))
    return v.ko('encaissement.numero', 'FORMAT_TELEPHONE');
  if (typeof e.titulaire !== 'string' || !e.titulaire.trim() || e.titulaire.length > 120)
    return v.ko('encaissement.titulaire', 'REQUIS');
  return { operateur: e.operateur, numero: e.numero, titulaire: e.titulaire.trim() };
}

function validerHoraires(v: Verificateur, valeur: unknown): Plage[] | undefined {
  if (!Array.isArray(valeur) || valeur.length > 50) return v.ko('horaires', 'LISTE_ATTENDUE');
  if (valeur.length === 0) return v.ko('horaires', 'REQUIS');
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
      !HEURE.test(h.fermeture)
    )
      return v.ko(`horaires[${i}]`, 'HORAIRE_INVALIDE');
    plages.push({ jour: h.jour as number, ouverture: h.ouverture, fermeture: h.fermeture });
  }
  return plages;
}

const TYPES_TABLE_MAX = 10;
const TRANCHES_MAX = 30;
const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

/** Types de table : noms distincts, prix d'au moins `PRIX_RESERVATION_MIN`, un `id` stable pour chacun. */
function validerTypesTable(v: Verificateur, valeur: unknown): TypeTable[] | undefined {
  const champ = 'services.typesTable';
  if (!Array.isArray(valeur) || valeur.length > TYPES_TABLE_MAX)
    return v.ko(champ, 'LISTE_ATTENDUE');
  const types: TypeTable[] = [];
  for (const [i, t] of valeur.entries()) {
    const ou = `${champ}[${i}]`;
    if (!estObjet(t)) return v.ko(ou, 'OBJET_ATTENDU');
    const nom = typeof t.nom === 'string' ? t.nom.trim() : '';
    if (!nom) return v.ko(`${ou}.nom`, 'REQUIS');
    if (nom.length > 40) return v.ko(`${ou}.nom`, 'TROP_LONG');
    if (types.some((x) => x.nom.toLowerCase() === nom.toLowerCase()))
      return v.ko(`${ou}.nom`, 'DOUBLON');
    const prix = v.entier(`${ou}.prix`, t.prix, PRIX_RESERVATION_MIN);
    const places = v.entier(`${ou}.places`, t.places, 1);
    if (prix === undefined || places === undefined) return undefined;
    if (prix > 1_000_000) return v.ko(`${ou}.prix`, 'TROP_GRAND');
    if (places > 1_000) return v.ko(`${ou}.places`, 'TROP_GRAND');
    if (t.id !== undefined && (typeof t.id !== 'string' || !UUID.test(t.id)))
      return v.ko(`${ou}.id`, 'UUID_ATTENDU');
    const id = typeof t.id === 'string' ? t.id.toLowerCase() : randomUUID();
    if (types.some((x) => x.id === id)) return v.ko(`${ou}.id`, 'DOUBLON');
    types.push({ id, nom, prix, places });
  }
  return types;
}

/** Tranches réservables ; deux tranches d'un même jour ne commencent pas à la même heure. */
function validerTranches(v: Verificateur, valeur: unknown): TrancheReservation[] | undefined {
  const champ = 'services.tranchesReservation';
  if (!Array.isArray(valeur) || valeur.length > TRANCHES_MAX) return v.ko(champ, 'LISTE_ATTENDUE');
  const tranches: TrancheReservation[] = [];
  const debuts = new Set<string>();
  for (const [i, t] of valeur.entries()) {
    const ou = `${champ}[${i}]`;
    if (
      !estObjet(t) ||
      typeof t.debut !== 'string' ||
      typeof t.fin !== 'string' ||
      !HEURE.test(t.debut) ||
      !HEURE.test(t.fin) ||
      t.debut === t.fin ||
      !Array.isArray(t.jours) ||
      !t.jours.length ||
      !t.jours.every((j) => Number.isInteger(j) && j >= 1 && j <= 7)
    )
      return v.ko(ou, 'TRANCHE_INVALIDE');
    const jours = [...new Set(t.jours as number[])].sort((a, b) => a - b);
    for (const j of jours) {
      const cle = `${j} ${t.debut}`;
      if (debuts.has(cle)) return v.ko(ou, 'DOUBLON');
      debuts.add(cle);
    }
    tranches.push({ jours, debut: t.debut, fin: t.fin });
  }
  return tranches;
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
  if (s.typesTable !== undefined) {
    r.typesTable = validerTypesTable(v, s.typesTable);
    if (r.typesTable?.length) r.placesParCreneau = r.typesTable.reduce((n, t) => n + t.places, 0);
  }
  if (s.tranchesReservation !== undefined)
    r.tranchesReservation = validerTranches(v, s.tranchesReservation);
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
