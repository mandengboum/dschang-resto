import { randomUUID } from 'node:crypto';
import { Inject, Injectable } from '@nestjs/common';
import {
  PRIX_RESERVATION_MIN,
  type Evenement,
  type Page,
  type StatutRestaurant,
  type TrancheReservation,
  type TypeTable,
} from '@resto/contracts';
import { BASE, type Base, type Executant } from '../base/base.js';
import {
  ErreurMetier,
  introuvable,
  nonProprietaire,
  platIntrouvable,
  validation,
} from '../commun/erreurs.js';
import { estAdmin, exiger, type Identite } from '../commun/identite.js';
import { estOuvert, jourPrecedent, momentLocal, type Plage } from '../domaine/horaires.js';
import {
  validerPlat,
  validerRestaurant,
  type SaisiePlat,
  type SaisieRestaurant,
} from '../domaine/validation.js';
import {
  DECISIONS,
  motifRequis,
  transitionRestaurantPermise,
  type Decision,
} from '../domaine/statuts.js';
import { StockageMedias } from '../medias/stockage.js';
import { ajouterEvenement } from './outbox.js';

export const HORLOGE = Symbol('HORLOGE');
export interface Horloge {
  maintenant(): Date;
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export const estUuid = (v: unknown): v is string => typeof v === 'string' && UUID.test(v);

// ---------- Lignes SQL et représentation API ----------

interface LigneRestaurant {
  id: string;
  proprietaire_id: string;
  nom: string;
  description: string | null;
  adresse: string;
  quartier: string;
  telephone: string;
  photos: string[];
  video_id: string | null;
  position_lat: number | null;
  position_lng: number | null;
  statut: StatutRestaurant;
  livraison: boolean;
  emporter: boolean;
  reservation: boolean;
  frais_livraison: number;
  zone_livraison: string[];
  places_par_creneau: number;
  duree_creneau_minutes: number;
  types_table: TypeTable[];
  tranches_reservation: TrancheReservation[];
  delai_preparation_minutes: number;
  note_moyenne: number | null;
  nombre_avis: number;
  cuisines: string[];
  horaires: Plage[];
  prix_moyen: number | null;
  logo_url: string | null;
  whatsapp: string | null;
  email_contact: string | null;
  responsable_nom: string | null;
  responsable_fonction: 'proprietaire' | 'gerant' | null;
  responsable_cni: string | null;
  niu: string | null;
  rccm: string | null;
  momo_operateur: 'mtn' | 'orange' | null;
  momo_numero: string | null;
  momo_titulaire: string | null;
}

/** Objet sans les clés `null` (les champs vides n'apparaissent pas dans la réponse). */
function sansNuls<T extends Record<string, unknown>>(o: T): Partial<T> {
  return Object.fromEntries(
    Object.entries(o).filter(([, v]) => v !== null && v !== undefined),
  ) as Partial<T>;
}

interface LignePlat {
  id: string;
  restaurant_id: string;
  nom: string;
  description: string | null;
  categorie: string;
  prix: number;
  photo_url: string | null;
  disponible: boolean;
}

/** Un morceau en base64 (683 Kio) tient dans un message NATS (1 Mio au plus). */
const MORCEAU_IMAGE = 512 * 1024;
/** Au-delà de toute image acceptée : borne la position demandée (entier SQL). */
const TAILLE_MAX_LUE = 2 ** 30;

const SELECT_RESTAURANT = `
  SELECT r.*,
    COALESCE((SELECT array_agg(rc.cuisine ORDER BY rc.cuisine)
              FROM restaurant_cuisines rc WHERE rc.restaurant_id = r.id), '{}') AS cuisines,
    COALESCE((SELECT json_agg(json_build_object('jour', h.jour,
                'ouverture', to_char(h.ouverture, 'HH24:MI'),
                'fermeture', to_char(h.fermeture, 'HH24:MI')) ORDER BY h.jour, h.ouverture)
              FROM horaires h WHERE h.restaurant_id = r.id), '[]') AS horaires,
    (SELECT floor(avg(p.prix))::int FROM plats p
      WHERE p.restaurant_id = r.id AND p.supprime_le IS NULL AND p.disponible
        AND p.categorie = 'plat') AS prix_moyen
  FROM restaurants r`;

const ORDRE_CATEGORIES = `array_position(ARRAY['entree','plat','grillades','dessert','boisson'], categorie)`;

/** Types de table du restaurant ; à défaut, « Standard » au prix minimum, avec l'id du restaurant. */
function typesTable(l: LigneRestaurant): TypeTable[] {
  if (l.types_table.length) return l.types_table;
  if (l.places_par_creneau <= 0) return [];
  return [{ id: l.id, nom: 'Standard', prix: PRIX_RESERVATION_MIN, places: l.places_par_creneau }];
}

export function services(l: LigneRestaurant) {
  return {
    livraison: l.livraison,
    emporter: l.emporter,
    reservation: l.reservation,
    fraisLivraison: l.frais_livraison,
    zoneLivraison: l.zone_livraison,
    placesParCreneau: l.places_par_creneau,
    dureeCreneauMinutes: l.duree_creneau_minutes,
    typesTable: typesTable(l),
    tranchesReservation: l.tranches_reservation,
    delaiPreparationMinutes: l.delai_preparation_minutes,
  };
}

function resume(l: LigneRestaurant, maintenant: Date) {
  return {
    id: l.id,
    nom: l.nom,
    quartier: l.quartier,
    cuisines: l.cuisines,
    ...(l.photos[0] ? { photoUrl: l.photos[0] } : {}),
    ...(l.prix_moyen !== null ? { prixMoyen: l.prix_moyen } : {}),
    // Sans avis publié, pas de note (0 laisserait croire à une mauvaise note).
    ...(l.nombre_avis > 0 && l.note_moyenne !== null ? { noteMoyenne: l.note_moyenne } : {}),
    nombreAvis: l.nombre_avis,
    ouvertMaintenant: estOuvert(l.horaires, maintenant),
    services: services(l),
    ...(l.position_lat !== null && l.position_lng !== null
      ? { position: { lat: l.position_lat, lng: l.position_lng } }
      : {}),
  };
}

/**
 * Fiche complète. `prive` (propriétaire ou admin) ajoute le responsable, les papiers et le compte
 * d'encaissement, jamais montrés aux clients.
 */
function complet(l: LigneRestaurant, maintenant: Date, prive = false) {
  const responsable = sansNuls({
    nom: l.responsable_nom,
    fonction: l.responsable_fonction,
    numeroCni: l.responsable_cni,
  });
  const infosLegales = sansNuls({ niu: l.niu, rccm: l.rccm });
  return {
    ...(l.logo_url ? { logoUrl: l.logo_url } : {}),
    ...(l.whatsapp ? { whatsapp: l.whatsapp } : {}),
    ...(l.email_contact ? { email: l.email_contact } : {}),
    ...(prive && {
      responsable,
      infosLegales,
      ...(l.momo_operateur && l.momo_numero
        ? {
            encaissement: {
              operateur: l.momo_operateur,
              numero: l.momo_numero,
              titulaire: l.momo_titulaire ?? '',
            },
          }
        : {}),
    }),
    ...resume(l, maintenant),
    description: l.description ?? undefined,
    adresse: l.adresse,
    telephone: l.telephone,
    photos: l.photos,
    ...(l.video_id ? { videoUrl: `/api/v1/videos/${l.video_id}` } : {}),
    horaires: l.horaires,
    statut: l.statut,
    proprietaireId: l.proprietaire_id,
  };
}

export function plat(l: LignePlat) {
  return {
    id: l.id,
    restaurantId: l.restaurant_id,
    nom: l.nom,
    ...(l.description ? { description: l.description } : {}),
    categorie: l.categorie,
    prix: l.prix,
    ...(l.photo_url ? { photoUrl: l.photo_url } : {}),
    disponible: l.disponible,
  };
}

// ---------- Paramètres de requête ----------

export interface FiltresListe {
  quartier?: string;
  cuisine?: string;
  prixMax?: number;
  livraison?: boolean;
  ouvertMaintenant?: boolean;
  page: number;
  taillePage: number;
}

type Requete = Record<string, unknown>;

export function lireFiltres(q: Requete): FiltresListe & { q?: string } {
  const erreurs: Record<string, string> = {};
  const texte = (c: string) => (typeof q[c] === 'string' && q[c] ? (q[c] as string) : undefined);
  const booleen = (c: string) => {
    if (q[c] === undefined) return undefined;
    if (q[c] === 'true') return true;
    if (q[c] === 'false') return false;
    erreurs[c] = 'BOOLEEN_ATTENDU';
    return undefined;
  };
  const entier = (c: string, min: number, max: number, defaut?: number) => {
    if (q[c] === undefined) return defaut;
    const n = Number(q[c]);
    if (!/^\d+$/.test(String(q[c])) || n < min || n > max) {
      erreurs[c] = 'ENTIER_ATTENDU';
      return defaut;
    }
    return n;
  };
  const f = {
    quartier: texte('quartier'),
    cuisine: texte('cuisine'),
    prixMax: entier('prixMax', 0, Number.MAX_SAFE_INTEGER),
    livraison: booleen('livraison'),
    ouvertMaintenant: booleen('ouvertMaintenant'),
    page: entier('page', 1, 100_000, 1)!,
    taillePage: entier('taillePage', 1, 50, 20)!,
    q: typeof q.q === 'string' ? q.q.trim() : undefined,
  };
  if (Object.keys(erreurs).length) throw validation(erreurs);
  return f;
}

// ---------- Service ----------

@Injectable()
export class RestaurantsService {
  constructor(
    @Inject(BASE) private readonly base: Base,
    @Inject(HORLOGE) private readonly horloge: Horloge,
    @Inject(StockageMedias) private readonly stockage: StockageMedias,
  ) {}

  private maintenant() {
    return this.horloge.maintenant();
  }

  /**
   * Un type de cuisine ajouté par un restaurateur n'est public qu'une fois porté par un restaurant
   * validé ; avant, seuls son auteur, les restaurants qui l'utilisent et l'admin le voient.
   */
  async categories(moi: Identite) {
    type Ligne = { code: string; libelle_fr: string; libelle_en: string };
    const [q, c] = await Promise.all([
      this.base.query<Ligne>(
        'SELECT code, libelle_fr, libelle_en FROM quartiers ORDER BY ordre, code',
      ),
      this.base.query<Ligne>(
        `SELECT code, libelle_fr, libelle_en FROM cuisines c
         WHERE c.cree_par IS NULL OR $1 OR c.cree_par = $2
           OR EXISTS (SELECT 1 FROM restaurant_cuisines rc
                      JOIN restaurants r ON r.id = rc.restaurant_id
                      WHERE rc.cuisine = c.code
                        AND (r.statut = 'valide' OR r.proprietaire_id = $2))
         ORDER BY ordre, code`,
        [estAdmin(moi), estUuid(moi.utilisateurId) ? moi.utilisateurId : null],
      ),
    ]);
    const map = (r: { code: string; libelle_fr: string; libelle_en: string }) => ({
      code: r.code,
      libelle: { fr: r.libelle_fr, en: r.libelle_en },
    });
    return { quartiers: q.rows.map(map), cuisines: c.rows.map(map) };
  }

  /** Restaurants validés, filtrés et paginés. */
  async lister(f: FiltresListe): Promise<Page<ReturnType<typeof resume>>> {
    const params: unknown[] = [];
    const p = (v: unknown) => `$${params.push(v)}`;
    const conditions = [`x.statut = 'valide'`];
    if (f.quartier) conditions.push(`x.quartier = ${p(f.quartier)}`);
    if (f.cuisine)
      conditions.push(
        `EXISTS (SELECT 1 FROM restaurant_cuisines rc WHERE rc.restaurant_id = x.id AND rc.cuisine = ${p(f.cuisine)})`,
      );
    if (f.prixMax !== undefined) conditions.push(`x.prix_moyen <= ${p(f.prixMax)}`);
    if (f.livraison !== undefined) conditions.push(`x.livraison = ${p(f.livraison)}`);
    if (f.ouvertMaintenant !== undefined) {
      const t = momentLocal(this.maintenant());
      const j = p(t.jour);
      const jp = p(jourPrecedent(t.jour));
      const m = p(t.minutes);
      const min = (c: string) => `(extract(hour from h.${c}) * 60 + extract(minute from h.${c}))`;
      const ouvert = `EXISTS (SELECT 1 FROM horaires h WHERE h.restaurant_id = x.id AND (
        (${min('ouverture')} < ${min('fermeture')} AND h.jour = ${j}
          AND ${m} >= ${min('ouverture')} AND ${m} < ${min('fermeture')})
        OR (${min('ouverture')} >= ${min('fermeture')} AND (
          (h.jour = ${j} AND ${m} >= ${min('ouverture')})
          OR (h.jour = ${jp} AND ${m} < ${min('fermeture')})))))`;
      conditions.push(f.ouvertMaintenant ? ouvert : `NOT ${ouvert}`);
    }
    const limite = p(f.taillePage);
    const decalage = p((f.page - 1) * f.taillePage);
    const { rows } = await this.base.query<LigneRestaurant & { total: string }>(
      `SELECT x.*, count(*) OVER () AS total FROM (${SELECT_RESTAURANT}) x
       WHERE ${conditions.join(' AND ')}
       ORDER BY x.nom, x.id LIMIT ${limite} OFFSET ${decalage}`,
      params,
    );
    const maintenant = this.maintenant();
    return {
      elements: rows.map((r) => resume(r, maintenant)),
      page: f.page,
      taillePage: f.taillePage,
      total: rows[0] ? Number(rows[0].total) : await this.compter(conditions, params),
    };
  }

  // Page vide au-delà de la dernière : on recompte pour donner un total juste.
  private async compter(conditions: string[], params: unknown[]) {
    const { rows } = await this.base.query<{ n: string }>(
      `SELECT count(*) AS n FROM (${SELECT_RESTAURANT}) x WHERE ${conditions.join(' AND ')}`,
      params.slice(0, params.length - 2),
    );
    return Number(rows[0]!.n);
  }

  private async ligne(id: string, client: Executant = this.base): Promise<LigneRestaurant> {
    if (!estUuid(id)) throw introuvable();
    const { rows } = await client.query<LigneRestaurant>(`${SELECT_RESTAURANT} WHERE r.id = $1`, [
      id,
    ]);
    if (!rows[0]) throw introuvable();
    return rows[0];
  }

  private peutGerer(l: LigneRestaurant, moi: Identite) {
    return estAdmin(moi) || (!!moi.utilisateurId && l.proprietaire_id === moi.utilisateurId);
  }

  /** Propriétaire ou admin, sinon 403 (404 si le restaurant n'existe pas). */
  private async ligneGeree(id: string, moi: Identite, client?: Executant) {
    exiger(moi);
    const l = await this.ligne(id, client);
    if (!this.peutGerer(l, moi)) throw nonProprietaire();
    return l;
  }

  /** Fiche avec la carte. Un restaurant non validé n'est visible que de son propriétaire et de l'admin. */
  async lire(id: string, moi: Identite) {
    const l = await this.ligne(id);
    if (l.statut !== 'valide' && !this.peutGerer(l, moi)) throw introuvable();
    const { rows } = await this.base.query<LignePlat>(
      `SELECT * FROM plats WHERE restaurant_id = $1 AND supprime_le IS NULL
       ORDER BY ${ORDRE_CATEGORIES}, nom`,
      [id],
    );
    return { ...complet(l, this.maintenant(), this.peutGerer(l, moi)), carte: rows.map(plat) };
  }

  async mesRestaurants(moi: Identite) {
    const id = exiger(moi, 'restaurateur');
    const { rows } = await this.base.query<LigneRestaurant>(
      `${SELECT_RESTAURANT} WHERE r.proprietaire_id = $1 ORDER BY r.cree_le, r.id`,
      [id],
    );
    const maintenant = this.maintenant();
    return rows.map((r) => complet(r, maintenant, true));
  }

  async listerAdmin(moi: Identite, statut: unknown) {
    exiger(moi, 'admin');
    const statuts = ['en_attente', 'valide', 'suspendu', 'refuse'];
    if (statut !== undefined && !statuts.includes(statut as string))
      throw validation({ statut: 'VALEUR_NON_PERMISE' });
    const { rows } = await this.base.query<LigneRestaurant>(
      `${SELECT_RESTAURANT} WHERE ($1::text IS NULL OR r.statut = $1) ORDER BY r.cree_le, r.id`,
      [statut ?? null],
    );
    const maintenant = this.maintenant();
    return rows.map((r) => complet(r, maintenant, true));
  }

  private async verifierCategories(client: Executant, s: SaisieRestaurant) {
    const erreurs: Record<string, string> = {};
    if (s.quartier) {
      const { rowCount } = await client.query('SELECT 1 FROM quartiers WHERE code = $1', [
        s.quartier,
      ]);
      if (!rowCount) erreurs.quartier = 'QUARTIER_INCONNU';
    }
    const verifierListe = async (champ: string, table: string, codes?: string[]) => {
      if (!codes?.length) return;
      const { rows } = await client.query<{ code: string }>(
        `SELECT code FROM ${table} WHERE code = ANY($1)`,
        [codes],
      );
      if (rows.length !== codes.length) erreurs[champ] = 'CODE_INCONNU';
    };
    await verifierListe('cuisines', 'cuisines', s.cuisines);
    await verifierListe('services.zoneLivraison', 'quartiers', s.services?.zoneLivraison);
    if (Object.keys(erreurs).length) throw validation(erreurs);
  }

  /**
   * Associe la vidéo au restaurant (envoyée par la personne ou par le propriétaire), puis efface
   * l'ancienne si plus aucune fiche ne la montre.
   */
  private async ecrireVideo(
    client: Executant,
    id: string,
    s: SaisieRestaurant,
    moi: Identite,
    avant?: LigneRestaurant,
  ) {
    const ancienne = avant?.video_id ?? null;
    if (s.videoId === undefined || s.videoId === ancienne) return;
    if (s.videoId) {
      const { rowCount } = await client.query(
        'SELECT 1 FROM videos WHERE id = $1 AND proprietaire_id = ANY($2::uuid[])',
        [s.videoId, [moi.utilisateurId, avant?.proprietaire_id].filter(estUuid)],
      );
      if (!rowCount) throw validation({ videoUrl: 'VIDEO_INCONNUE' });
    }
    await client.query('UPDATE restaurants SET video_id = $2, modifie_le = now() WHERE id = $1', [
      id,
      s.videoId,
    ]);
    if (ancienne)
      await client.query(
        `DELETE FROM videos WHERE id = $1
           AND NOT EXISTS (SELECT 1 FROM restaurants WHERE video_id = $1)`,
        [ancienne],
      );
  }

  private async ecrireListes(client: Executant, id: string, s: SaisieRestaurant) {
    if (s.cuisines) {
      await client.query('DELETE FROM restaurant_cuisines WHERE restaurant_id = $1', [id]);
      await client.query(
        'INSERT INTO restaurant_cuisines (restaurant_id, cuisine) SELECT $1, unnest($2::text[])',
        [id, s.cuisines],
      );
    }
    if (s.horaires) {
      await client.query('DELETE FROM horaires WHERE restaurant_id = $1', [id]);
      for (const h of s.horaires)
        await client.query(
          'INSERT INTO horaires (restaurant_id, jour, ouverture, fermeture) VALUES ($1, $2, $3, $4)',
          [id, h.jour, h.ouverture, h.fermeture],
        );
    }
  }

  /** Logo, contacts, responsable, papiers et encaissement : seuls les champs fournis changent. */
  private async ecrireInfos(client: Executant, id: string, s: SaisieRestaurant) {
    const colonnes: [string, unknown][] = [];
    const champ = (col: string, v: unknown) => v !== undefined && colonnes.push([col, v]);
    champ('logo_url', s.logoUrl);
    champ('whatsapp', s.whatsapp);
    champ('email_contact', s.email);
    champ('responsable_nom', s.responsable?.nom);
    champ('responsable_fonction', s.responsable?.fonction);
    champ('responsable_cni', s.responsable?.numeroCni);
    champ('niu', s.infosLegales?.niu);
    champ('rccm', s.infosLegales?.rccm);
    if (s.encaissement !== undefined) {
      colonnes.push(['momo_operateur', s.encaissement?.operateur ?? null]);
      colonnes.push(['momo_numero', s.encaissement?.numero ?? null]);
      colonnes.push(['momo_titulaire', s.encaissement?.titulaire ?? null]);
    }
    if (!colonnes.length) return;
    const sets = colonnes.map(([col], i) => `${col} = $${i + 2}`);
    await client.query(`UPDATE restaurants SET ${sets.join(', ')} WHERE id = $1`, [
      id,
      ...colonnes.map(([, v]) => v),
    ]);
  }

  /** Inscription par un restaurateur : statut en_attente, événement `soumis`. */
  async inscrire(moi: Identite, corps: unknown) {
    const proprietaireId = exiger(moi, 'restaurateur');
    const r = validerRestaurant(corps, true);
    if (!r.ok) throw validation(r.erreurs);
    const s = r.valeur;
    const id = randomUUID();
    await this.base.transaction(async (c) => {
      await this.verifierCategories(c, s);
      const sv = s.services ?? {};
      await c.query(
        `INSERT INTO restaurants (id, proprietaire_id, nom, description, adresse, quartier, telephone,
           photos, position_lat, position_lng, livraison, emporter, reservation, frais_livraison,
           zone_livraison, places_par_creneau, duree_creneau_minutes, delai_preparation_minutes,
           types_table, tranches_reservation)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$20)`,
        [
          id,
          proprietaireId,
          s.nom,
          s.description ?? null,
          s.adresse,
          s.quartier,
          s.telephone,
          s.photos ?? [],
          s.position!.lat,
          s.position!.lng,
          sv.livraison ?? false,
          sv.emporter ?? false,
          sv.reservation ?? false,
          sv.fraisLivraison ?? 0,
          sv.zoneLivraison ?? [],
          sv.placesParCreneau ?? 0,
          sv.dureeCreneauMinutes ?? 60,
          sv.delaiPreparationMinutes ?? 20,
          JSON.stringify(sv.typesTable ?? []),
          JSON.stringify(sv.tranchesReservation ?? []),
        ],
      );
      await this.ecrireListes(c, id, s);
      await this.ecrireInfos(c, id, s);
      await this.ecrireVideo(c, id, s, moi);
      await ajouterEvenement(c, 'restaurants.restaurant.soumis', {
        restaurantId: id,
        proprietaireId,
        nom: s.nom!,
      });
    });
    return complet(await this.ligne(id), this.maintenant(), true);
  }

  /**
   * Modification partielle par le propriétaire ou l'admin. Les listes (cuisines, photos, horaires,
   * zoneLivraison) sont remplacées en entier. Un restaurant `refuse` modifié par son propriétaire
   * repasse `en_attente` et republie `soumis`.
   */
  async modifier(id: string, moi: Identite, corps: unknown) {
    const r = validerRestaurant(corps, false);
    await this.base.transaction(async (c) => {
      const avant = await this.ligneGeree(id, moi, c);
      if (!r.ok) throw validation(r.erreurs);
      const s = r.valeur;
      await this.verifierCategories(c, s);

      const colonnes: [string, unknown][] = [];
      const champ = (col: string, v: unknown) => v !== undefined && colonnes.push([col, v]);
      champ('nom', s.nom);
      champ('description', s.description);
      champ('adresse', s.adresse);
      champ('quartier', s.quartier);
      champ('telephone', s.telephone);
      champ('photos', s.photos);
      champ('position_lat', s.position?.lat);
      champ('position_lng', s.position?.lng);
      const sv = s.services ?? {};
      champ('livraison', sv.livraison);
      champ('emporter', sv.emporter);
      champ('reservation', sv.reservation);
      champ('frais_livraison', sv.fraisLivraison);
      champ('zone_livraison', sv.zoneLivraison);
      champ('places_par_creneau', sv.placesParCreneau);
      champ('duree_creneau_minutes', sv.dureeCreneauMinutes);
      champ('delai_preparation_minutes', sv.delaiPreparationMinutes);
      champ('types_table', sv.typesTable && JSON.stringify(sv.typesTable));
      champ(
        'tranches_reservation',
        sv.tranchesReservation && JSON.stringify(sv.tranchesReservation),
      );
      const resoumis = avant.statut === 'refuse' && avant.proprietaire_id === moi.utilisateurId;
      if (resoumis) {
        colonnes.push(['statut', 'en_attente']);
        colonnes.push(['motif_statut', null]);
      }
      if (colonnes.length) {
        const sets = colonnes.map(([col], i) => `${col} = $${i + 2}`);
        await c.query(
          `UPDATE restaurants SET ${sets.join(', ')}, modifie_le = now() WHERE id = $1`,
          [id, ...colonnes.map(([, v]) => v)],
        );
      }
      await this.ecrireListes(c, id, s);
      await this.ecrireInfos(c, id, s);
      await this.ecrireVideo(c, id, s, moi, avant);

      const apres = await this.ligne(id, c);
      if (resoumis)
        await ajouterEvenement(c, 'restaurants.restaurant.soumis', {
          restaurantId: id,
          proprietaireId: apres.proprietaire_id,
          nom: apres.nom,
        });
      const champsServices = ['livraison', 'emporter', 'reservation', 'frais_livraison'] as const;
      if (champsServices.some((k) => avant[k] !== apres[k]))
        await ajouterEvenement(c, 'restaurants.services.modifies', {
          restaurantId: id,
          livraison: apres.livraison,
          emporter: apres.emporter,
          reservation: apres.reservation,
          fraisLivraison: apres.frais_livraison,
        });
    });
    return complet(await this.ligne(id), this.maintenant(), true);
  }

  /** Décision de l'admin : en_attente → valide | refuse ; valide ↔ suspendu. */
  async decider(id: string, moi: Identite, corps: unknown) {
    const adminId = exiger(moi, 'admin');
    const b = (typeof corps === 'object' && corps !== null ? corps : {}) as Record<string, unknown>;
    const decision = b.decision as Decision;
    if (!DECISIONS.includes(decision)) throw validation({ decision: 'VALEUR_NON_PERMISE' });
    const motif = typeof b.motif === 'string' ? b.motif.trim() : '';
    if (motifRequis(decision) && !motif) throw new ErreurMetier('MOTIF_REQUIS', 400);
    if (motif.length > 1000) throw validation({ motif: 'TROP_LONG' });

    await this.base.transaction(async (c) => {
      const l = await this.ligne(id, c);
      await c.query('SELECT 1 FROM restaurants WHERE id = $1 FOR UPDATE', [id]);
      if (!transitionRestaurantPermise(l.statut, decision))
        throw new ErreurMetier('TRANSITION_INTERDITE', 409, { de: l.statut, vers: decision });
      await c.query(
        'UPDATE restaurants SET statut = $2, motif_statut = $3, modifie_le = now() WHERE id = $1',
        [id, decision, motif || null],
      );
      const base = { restaurantId: id, proprietaireId: l.proprietaire_id, adminId };
      if (decision === 'valide') await ajouterEvenement(c, 'restaurants.restaurant.valide', base);
      else if (decision === 'refuse')
        await ajouterEvenement(c, 'restaurants.restaurant.refuse', { ...base, motif });
      else await ajouterEvenement(c, 'restaurants.restaurant.suspendu', { ...base, motif });
    });
    return complet(await this.ligne(id), this.maintenant(), true);
  }

  // ---------- Carte ----------

  async creerPlat(restaurantId: string, moi: Identite, corps: unknown) {
    await this.ligneGeree(restaurantId, moi);
    const r = validerPlat(corps, true);
    if (!r.ok) throw validation(r.erreurs);
    const p = r.valeur;
    const { rows } = await this.base.query<LignePlat>(
      `INSERT INTO plats (id, restaurant_id, nom, description, categorie, prix, photo_url, disponible)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING *`,
      [
        randomUUID(),
        restaurantId,
        p.nom,
        p.description ?? null,
        p.categorie ?? 'plat',
        p.prix,
        p.photoUrl ?? null,
        p.disponible ?? true,
      ],
    );
    return plat(rows[0]!);
  }

  async modifierPlat(restaurantId: string, platId: string, moi: Identite, corps: unknown) {
    await this.ligneGeree(restaurantId, moi);
    const r = validerPlat(corps, false);
    if (!r.ok) throw validation(r.erreurs);
    const p: SaisiePlat = r.valeur;
    const colonnes: [string, unknown][] = [];
    const champ = (col: string, v: unknown) => v !== undefined && colonnes.push([col, v]);
    champ('nom', p.nom);
    champ('description', p.description);
    champ('categorie', p.categorie);
    champ('prix', p.prix);
    champ('photo_url', p.photoUrl);
    champ('disponible', p.disponible);
    const sets = colonnes.map(([col], i) => `${col} = $${i + 3}`);
    const { rows } = await this.base.query<LignePlat>(
      `UPDATE plats SET ${[...sets, 'modifie_le = now()'].join(', ')}
       WHERE id = $1 AND restaurant_id = $2 AND supprime_le IS NULL RETURNING *`,
      [estUuid(platId) ? platId : null, restaurantId, ...colonnes.map(([, v]) => v)],
    );
    if (!rows[0]) throw platIntrouvable();
    return plat(rows[0]);
  }

  /** Suppression logique : le plat quitte la carte mais reste connu de `carte.verifier`. */
  async supprimerPlat(restaurantId: string, platId: string, moi: Identite) {
    await this.ligneGeree(restaurantId, moi);
    const { rowCount } = await this.base.query(
      `UPDATE plats SET supprime_le = now(), disponible = false, modifie_le = now()
       WHERE id = $1 AND restaurant_id = $2 AND supprime_le IS NULL`,
      [estUuid(platId) ? platId : null, restaurantId],
    );
    if (!rowCount) throw platIntrouvable();
  }

  // ---------- Recherche ----------

  /** Recherche par nom de plat, insensible aux accents et à la casse, dans les restaurants validés. */
  async rechercherPlats(f: FiltresListe & { q?: string }) {
    if (!f.q || f.q.length < 2) throw validation({ q: 'TROP_COURT' });
    const params: unknown[] = [f.q];
    const p = (v: unknown) => `$${params.push(v)}`;
    const conditions = [
      `r.statut = 'valide'`,
      `pl.supprime_le IS NULL`,
      `pl.disponible`,
      `(texte_normalise(pl.nom) LIKE '%' || replace(replace(replace(texte_normalise($1), '\\', '\\\\'), '%', '\\%'), '_', '\\_') || '%'
        OR texte_normalise($1) <% texte_normalise(pl.nom))`,
    ];
    if (f.quartier) conditions.push(`r.quartier = ${p(f.quartier)}`);
    if (f.livraison !== undefined) conditions.push(`r.livraison = ${p(f.livraison)}`);
    if (f.prixMax !== undefined) conditions.push(`pl.prix <= ${p(f.prixMax)}`);
    const limite = p(f.taillePage);
    const decalage = p((f.page - 1) * f.taillePage);
    const { rows } = await this.base.query<LignePlat & { total: string }>(
      `SELECT pl.*, count(*) OVER () AS total
       FROM plats pl JOIN restaurants r ON r.id = pl.restaurant_id
       WHERE ${conditions.join(' AND ')}
       ORDER BY word_similarity(texte_normalise($1), texte_normalise(pl.nom)) DESC, pl.prix, pl.id
       LIMIT ${limite} OFFSET ${decalage}`,
      params,
    );
    let total = rows[0] ? Number(rows[0].total) : 0;
    if (!rows[0] && f.page > 1) {
      const c = await this.base.query<{ n: string }>(
        `SELECT count(*) AS n FROM plats pl JOIN restaurants r ON r.id = pl.restaurant_id
         WHERE ${conditions.join(' AND ')}`,
        params.slice(0, params.length - 2),
      );
      total = Number(c.rows[0]!.n);
    }
    const ids = [...new Set(rows.map((r) => r.restaurant_id))];
    const restos = ids.length
      ? (await this.base.query<LigneRestaurant>(`${SELECT_RESTAURANT} WHERE r.id = ANY($1)`, [ids]))
          .rows
      : [];
    const parId = new Map(restos.map((r) => [r.id, r]));
    const maintenant = this.maintenant();
    return {
      elements: rows.map((r) => ({
        plat: plat(r),
        restaurant: resume(parId.get(r.restaurant_id)!, maintenant),
      })),
      page: f.page,
      taillePage: f.taillePage,
      total,
    };
  }

  // ---------- Événements du service Avis ----------

  /**
   * Applique `avis.avis.publie` / `avis.avis.masque` : reprend noteMoyenne et nombreAvis de
   * l'événement. Idempotent par id d'enveloppe ; un événement émis avant le dernier appliqué
   * (produitLe) est ignoré.
   */
  async appliquerNoteAvis(
    e: Evenement<'avis.avis.publie' | 'avis.avis.masque'>,
  ): Promise<'applique' | 'doublon' | 'perime' | 'restaurant_inconnu'> {
    const d = e.donnees;
    const produitLe = new Date(e.produitLe);
    if (
      !estUuid(e.id) ||
      Number.isNaN(produitLe.getTime()) ||
      typeof d?.noteMoyenne !== 'number' ||
      d.noteMoyenne < 0 ||
      d.noteMoyenne > 5 ||
      !Number.isInteger(d.nombreAvis) ||
      d.nombreAvis < 0
    )
      throw new ErreurMetier('EVENEMENT_INVALIDE', 400);
    return this.base.transaction(async (c) => {
      const nouveau = await c.query(
        'INSERT INTO evenements_traites (id, sujet) VALUES ($1, $2) ON CONFLICT (id) DO NOTHING',
        [e.id, e.sujet],
      );
      if (!nouveau.rowCount) return 'doublon';
      if (!estUuid(d.restaurantId)) return 'restaurant_inconnu';
      const maj = await c.query(
        `UPDATE restaurants SET note_moyenne = $2, nombre_avis = $3, avis_maj_le = $4
         WHERE id = $1 AND (avis_maj_le IS NULL OR avis_maj_le <= $4)`,
        [d.restaurantId, d.noteMoyenne, d.nombreAvis, produitLe],
      );
      if (maj.rowCount) return 'applique';
      const existe = await c.query('SELECT 1 FROM restaurants WHERE id = $1', [d.restaurantId]);
      return existe.rowCount ? 'perime' : 'restaurant_inconnu';
    });
  }

  // ---------- Requêtes internes (NATS) ----------

  async verifierCarte(restaurantId: string, platIds: string[]) {
    const l = await this.ligne(restaurantId);
    const ids = platIds.filter(estUuid);
    const { rows } = await this.base.query<LignePlat & { supprime_le: Date | null }>(
      'SELECT * FROM plats WHERE restaurant_id = $1 AND id = ANY($2)',
      [restaurantId, ids],
    );
    return {
      nom: l.nom,
      restaurantOuvert: estOuvert(l.horaires, this.maintenant()),
      statut: l.statut === 'valide' ? ('valide' as const) : ('autre' as const),
      services: { livraison: l.livraison, emporter: l.emporter, reservation: l.reservation },
      fraisLivraison: l.frais_livraison,
      zoneLivraison: l.zone_livraison,
      plats: rows.map((p) => ({
        platId: p.id,
        nom: p.nom,
        prix: p.prix,
        disponible: p.disponible && p.supprime_le === null,
      })),
    };
  }

  async estProprietaire(restaurantId: string, utilisateurId: string) {
    const l = await this.ligne(restaurantId);
    return { proprietaire: l.proprietaire_id === utilisateurId };
  }

  /** Pour l'en-tête des rapports PDF (sprint 2), quel que soit le statut du restaurant. */
  /** Comptes → Restaurants : restaurants d'un propriétaire (avant la suppression de son compte). */
  async restaurantsDe(utilisateurId: string) {
    const { rows } = await this.base.query<{ id: string }>(
      'SELECT id FROM restaurants WHERE proprietaire_id = $1 ORDER BY cree_le',
      [utilisateurId],
    );
    return { restaurantIds: rows.map((r) => r.id) };
  }

  /**
   * Compte supprimé : toutes ses images (photo de profil, pièces d'identité, photos des restaurants)
   * et ses vidéos sont effacées ; ses restaurants quittent la plateforme (`refuse`, statut final), sans responsable,
   * papiers, compte d'encaissement ni contacts. Le nom reste pour les commandes déjà passées.
   */
  async surCompteSupprime(
    e: Evenement<'comptes.utilisateur.supprime'>,
  ): Promise<'applique' | 'doublon'> {
    const id = e.donnees.utilisateurId;
    if (!estUuid(e.id) || !estUuid(id)) throw new ErreurMetier('EVENEMENT_INVALIDE', 400);
    return this.base.transaction(async (c) => {
      const nouveau = await c.query(
        'INSERT INTO evenements_traites (id, sujet) VALUES ($1, $2) ON CONFLICT (id) DO NOTHING',
        [e.id, e.sujet],
      );
      if (!nouveau.rowCount) return 'doublon';
      await c.query('DELETE FROM images WHERE proprietaire_id = $1', [id]);
      // Ses vidéos, et celle qu'un admin aurait mise sur sa fiche (video_id passe à NULL).
      await c.query(
        `DELETE FROM videos WHERE proprietaire_id = $1
            OR id IN (SELECT video_id FROM restaurants WHERE proprietaire_id = $1)`,
        [id],
      );
      await c.query(
        `UPDATE restaurants
            SET statut = 'refuse', motif_statut = 'Compte du propriétaire supprimé',
                telephone = '', whatsapp = NULL, email_contact = NULL, photos = '{}', logo_url = NULL,
                responsable_nom = NULL, responsable_fonction = NULL, responsable_cni = NULL,
                niu = NULL, rccm = NULL, momo_operateur = NULL, momo_numero = NULL,
                momo_titulaire = NULL, modifie_le = now()
          WHERE proprietaire_id = $1`,
        [id],
      );
      return 'applique';
    });
  }

  async resumeInterne(restaurantId: string) {
    const l = await this.ligne(restaurantId);
    type Ligne = { fr: string; en: string };
    const [quartiers, cuisines] = await Promise.all([
      this.base.query<Ligne>(
        'SELECT libelle_fr AS fr, libelle_en AS en FROM quartiers WHERE code = $1',
        [l.quartier],
      ),
      this.base.query<Ligne>(
        `SELECT libelle_fr AS fr, libelle_en AS en FROM cuisines
         WHERE code = ANY($1) ORDER BY ordre, code`,
        [l.cuisines],
      ),
    ]);
    return {
      nom: l.nom,
      quartier: l.quartier,
      ...(quartiers.rows[0] ? { quartierLibelle: quartiers.rows[0] } : {}),
      proprietaireId: l.proprietaire_id,
      adresse: l.adresse,
      telephone: l.telephone,
      ...(l.email_contact ? { email: l.email_contact } : {}),
      cuisines: cuisines.rows,
      ...(l.logo_url ? { logoUrl: l.logo_url } : {}),
      ...(l.photos[0] ? { photoUrl: l.photos[0] } : {}),
    };
  }

  /** Morceau d'une image publique, pour le logo des rapports PDF. Une image privée est « inconnue ». */
  async lireImageInterne(imageId: string, debut: number) {
    const introuvable = () => new ErreurMetier('IMAGE_INTROUVABLE', 404);
    if (!estUuid(imageId) || !Number.isInteger(debut) || debut < 0) throw introuvable();
    const position = Math.min(debut, TAILLE_MAX_LUE);
    const { rows } = await this.base.query<{
      type_mime: string;
      taille: number;
      morceau: Buffer | null;
      cloudinary_cloud: string | null;
    }>(
      `SELECT type_mime, taille, cloudinary_cloud,
              substring(octets FROM $2::int + 1 FOR $3::int) AS morceau
       FROM images WHERE id = $1 AND NOT privee`,
      [imageId, position, MORCEAU_IMAGE],
    );
    const img = rows[0];
    if (!img) throw introuvable();
    let { taille, morceau } = img;
    if (img.cloudinary_cloud !== null) {
      const tout = await this.stockage.lire(
        { id: imageId.toLowerCase(), genre: 'image', privee: false },
        img.type_mime,
        { octets: null, cloudinary_cloud: img.cloudinary_cloud },
      );
      taille = tout.length;
      morceau = tout.subarray(position, position + MORCEAU_IMAGE);
    }
    return { type: img.type_mime, taille, contenuBase64: morceau!.toString('base64') };
  }

  async configReservation(restaurantId: string) {
    const l = await this.ligne(restaurantId);
    return {
      nom: l.nom,
      statut: l.statut === 'valide' ? ('valide' as const) : ('autre' as const),
      actif: l.reservation,
      dureeCreneauMinutes: l.duree_creneau_minutes,
      placesParCreneau: l.places_par_creneau,
      horaires: l.horaires,
      tranches: l.tranches_reservation,
      typesTable: typesTable(l),
    };
  }
}
