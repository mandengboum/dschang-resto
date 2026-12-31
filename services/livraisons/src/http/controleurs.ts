import {
  Body,
  Controller,
  Get,
  HttpCode,
  Param,
  Patch,
  Post,
  Put,
  Query,
  Req,
} from '@nestjs/common';
import type {
  MotifExcuse,
  MotifReclamation,
  StatutCollaboration,
  StatutCourse,
  StatutLivreur,
  StatutReclamation,
  TypeProbleme,
} from '@resto/contracts';
import type { Request } from 'express';
import { STATUTS_COLLABORATION, STATUTS_COURSE, STATUTS_LIVREUR } from '../domaine/statuts.js';
import { joursInclus } from '../domaine/temps.js';
import { CoursesService } from '../metier/courses.service.js';
import { LitigesService } from '../metier/litiges.service.js';
import { LivreursService } from '../metier/livreurs.service.js';
import { PonctualiteService } from '../metier/ponctualite.service.js';
import type { DossierLivreur } from '../depot.js';
import { ErreurMetier, type CodeErreur } from './erreurs.js';
import { exigerIdentite } from './identite.js';
import { estUuid, Verificateur } from './validation.js';

const MOYENS = ['moto', 'velo', 'pied', 'voiture'] as const;
const PERIODE_MAX_JOURS = 366;
const TYPES_PROBLEME: readonly TypeProbleme[] = ['client_absent', 'code_refuse', 'repas_pris'];
const MOTIFS_RECLAMATION: readonly MotifReclamation[] = [
  'non_recue',
  'incomplete',
  'mauvais_etat',
  'signalement_injuste',
  'autre',
];
const MOTIFS_EXCUSE: readonly MotifExcuse[] = ['pluie', 'panne', 'accident', 'client', 'autre'];
const STATUTS_RECLAMATION: readonly StatutReclamation[] = ['ouverte', 'acceptee', 'refusee'];
type Corps = Record<string, unknown> | undefined;

const correlation = (req: Request) => req.header('x-request-id') ?? undefined;

function idOuIntrouvable(id: string, code: CodeErreur): string {
  if (!estUuid(id)) throw new ErreurMetier(code);
  return id.toLowerCase();
}

const IMAGE_PLATEFORME = /^\/api\/v1\/images\/[0-9a-f-]{36}$/i;
/** Code de la liste, ou nom écrit à la main (option « Autre »). */
const QUARTIER = /^[\p{L}\p{N}][\p{L}\p{N} .'’()-]{1,39}$/u;
const CNI = /^[A-Z0-9 -]{5,20}$/i;
const PLAQUE = /^[A-Z0-9 -]{4,15}$/i;

/** URL http(s), ou image envoyée sur la plateforme (`/api/v1/images/<id>`). */
function estUrl(v: unknown): boolean {
  if (typeof v !== 'string' || v.length > 500) return false;
  if (IMAGE_PLATEFORME.test(v)) return true;
  try {
    return ['http:', 'https:'].includes(new URL(v).protocol);
  } catch {
    return false;
  }
}

/** Photo de preuve facultative : seulement une image envoyée sur la plateforme, jamais un lien externe. */
function photoPlateforme(v: Verificateur, brut: unknown): string | undefined {
  if (brut === undefined || brut === null) return undefined;
  if (typeof brut === 'string' && IMAGE_PLATEFORME.test(brut)) return brut;
  v.invalide('photoUrl', 'image de la plateforme attendue');
  return undefined;
}

function booleen(v: Verificateur, nom: string, brut: unknown): boolean | undefined {
  if (brut === undefined) return undefined;
  if (brut === 'true' || brut === true) return true;
  if (brut === 'false' || brut === false) return false;
  v.invalide(nom, 'true ou false attendu');
  return undefined;
}

/** Période `du`-`au` (dates locales incluses), de 366 jours au plus. */
function lirePeriode(du: unknown, au: unknown): { du: string; au: string } {
  const v = new Verificateur();
  const p = { du: v.date('du', du), au: v.date('au', au) };
  v.verifier();
  const jours = joursInclus(p.du, p.au);
  if (jours < 1) throw new ErreurMetier('VALIDATION', { champs: { au: 'doit suivre du' } });
  if (jours > PERIODE_MAX_JOURS) {
    throw new ErreurMetier('VALIDATION', { champs: { au: `${PERIODE_MAX_JOURS} jours au plus` } });
  }
  return p;
}

/** Champ facultatif : absent = inchangé, `null` ou vide = effacé. */
function effacable(v: unknown): v is null | '' {
  return v === null || v === '';
}

/**
 * Lit les champs de profil d'un livreur (inscription ou modification) : photo, quartiers, dossier.
 * À l'inscription (`creation`), les valeurs vides sont simplement ignorées.
 */
function lireProfil(v: Verificateur, corps: Corps) {
  const c = corps ?? {};
  const r: {
    photoUrl?: string | null;
    pieceIdentiteUrl?: string | null;
    moyen?: string | null;
    zones?: string[];
    dossier?: Record<string, unknown>;
  } = {};
  for (const champ of ['photoUrl', 'pieceIdentiteUrl'] as const) {
    const x = c[champ];
    if (x === undefined) continue;
    if (effacable(x)) r[champ] = null;
    else if (!estUrl(x)) v.invalide(champ, 'URL http(s) attendue');
    else r[champ] = x as string;
  }
  if (c.moyen !== undefined)
    r.moyen = effacable(c.moyen) ? null : v.parmi('moyen', c.moyen, MOYENS);
  if (c.zones !== undefined) {
    if (
      !Array.isArray(c.zones) ||
      c.zones.length > 20 ||
      !c.zones.every((z) => typeof z === 'string' && QUARTIER.test(z))
    )
      v.invalide('zones', 'liste de quartiers attendue');
    else r.zones = [...new Set(c.zones as string[])];
  }
  const d: Record<string, unknown> = {};
  const texte = (cle: string, motif: RegExp) => {
    const x = c[cle];
    if (x === undefined) return;
    if (effacable(x)) d[cle] = null;
    else if (typeof x !== 'string' || !motif.test(x.trim())) v.invalide(cle, 'format invalide');
    else d[cle] = x.trim().toUpperCase();
  };
  texte('numeroCni', CNI);
  texte('numeroPermis', CNI);
  texte('immatriculation', PLAQUE);
  if (c.mobileMoney !== undefined) {
    const m = c.mobileMoney as Record<string, unknown> | null;
    if (m === null) d.mobileMoney = null;
    else if (typeof m !== 'object' || (m.operateur !== 'mtn' && m.operateur !== 'orange'))
      v.invalide('mobileMoney.operateur', 'mtn ou orange attendu');
    else
      d.mobileMoney = {
        operateur: m.operateur,
        numero: v.telephone('mobileMoney.numero', m.numero),
      };
  }
  if (c.contactUrgence !== undefined) {
    const u = c.contactUrgence as Record<string, unknown> | null;
    if (u === null) d.contactUrgence = null;
    else if (typeof u !== 'object') v.invalide('contactUrgence', 'objet attendu');
    else
      d.contactUrgence = {
        nom: v.texte('contactUrgence.nom', u.nom, 100),
        telephone: v.telephone('contactUrgence.telephone', u.telephone),
      };
  }
  if (Object.keys(d).length) r.dossier = d;
  return r;
}

/** Sans les valeurs `null` (inscription : rien à effacer). */
function sansNuls<T extends Record<string, unknown>>(o: T): T {
  return Object.fromEntries(
    Object.entries(o).filter(([, x]) => x !== null && x !== undefined),
  ) as T;
}

@Controller()
export class LivreursController {
  constructor(private readonly livreurs: LivreursService) {}

  @Post('livreurs')
  inscrire(@Req() req: Request, @Body() corps: Corps) {
    const identite = exigerIdentite(req);
    const v = new Verificateur();
    const nom = v.texte('nom', corps?.nom, 100);
    const telephone = v.telephone('telephone', corps?.telephone);
    const profil = lireProfil(v, corps);
    v.verifier();
    const dossier = profil.dossier ? sansNuls(profil.dossier) : undefined;
    return this.livreurs.inscrire(
      identite,
      {
        nom,
        telephone,
        ...(profil.pieceIdentiteUrl ? { pieceIdentiteUrl: profil.pieceIdentiteUrl } : {}),
        ...(profil.moyen ? { moyen: profil.moyen } : {}),
        ...(profil.photoUrl ? { photoUrl: profil.photoUrl } : {}),
        ...(profil.zones?.length ? { zones: profil.zones } : {}),
        ...(dossier && Object.keys(dossier).length ? { dossier: dossier as DossierLivreur } : {}),
      },
      correlation(req),
    );
  }

  @Patch('livreurs/moi')
  modifierMoi(@Req() req: Request, @Body() corps: Corps) {
    const identite = exigerIdentite(req);
    const v = new Verificateur();
    const nom = corps?.nom === undefined ? undefined : v.texte('nom', corps.nom, 100);
    const profil = lireProfil(v, corps);
    v.verifier();
    return this.livreurs.modifierMonProfil(identite, {
      ...(nom ? { nom } : {}),
      ...profil,
      ...(profil.dossier ? { dossier: profil.dossier as DossierLivreur } : {}),
    });
  }

  @Get('livreurs/moi')
  moi(@Req() req: Request) {
    return this.livreurs.moi(exigerIdentite(req));
  }

  @Put('livreurs/moi/disponibilite')
  disponibilite(@Req() req: Request, @Body() corps: Corps) {
    const identite = exigerIdentite(req);
    if (typeof corps?.disponible !== 'boolean') {
      throw new ErreurMetier('VALIDATION', { champs: { disponible: 'booléen attendu' } });
    }
    return this.livreurs.changerDisponibilite(identite, corps.disponible);
  }

  @Get('livreurs/moi/collaborations')
  mesCollaborations(@Req() req: Request) {
    return this.livreurs.mesCollaborations(exigerIdentite(req));
  }

  @Post('livreurs/moi/collaborations')
  demander(@Req() req: Request, @Body() corps: Corps) {
    const identite = exigerIdentite(req);
    const v = new Verificateur();
    const restaurantId = v.uuid('restaurantId', corps?.restaurantId);
    const message = v.texteOptionnel('message', corps?.message, 300);
    v.verifier();
    return this.livreurs.demanderCollaboration(identite, restaurantId, message, correlation(req));
  }

  @Get('livreurs/moi/gains')
  gains(@Req() req: Request, @Query('du') du: unknown, @Query('au') au: unknown) {
    const identite = exigerIdentite(req);
    const p = lirePeriode(du, au);
    return this.livreurs.gains(identite, p.du, p.au);
  }

  @Get('restaurants/:restaurantId/livreurs/gains')
  gainsDuRestaurant(
    @Req() req: Request,
    @Param('restaurantId') restaurantId: string,
    @Query('du') du: unknown,
    @Query('au') au: unknown,
  ) {
    const identite = exigerIdentite(req);
    idOuIntrouvable(restaurantId, 'RESTAURANT_INTROUVABLE');
    const p = lirePeriode(du, au);
    return this.livreurs.gainsDuRestaurant(identite, restaurantId, p.du, p.au);
  }

  @Get('restaurants/:restaurantId/livreurs')
  duRestaurant(@Req() req: Request, @Param('restaurantId') restaurantId: string) {
    const identite = exigerIdentite(req);
    return this.livreurs.livreursDuRestaurant(
      identite,
      idOuIntrouvable(restaurantId, 'RESTAURANT_INTROUVABLE'),
    );
  }

  @Post('restaurants/:restaurantId/livreurs')
  ajouter(@Req() req: Request, @Param('restaurantId') restaurantId: string, @Body() corps: Corps) {
    const identite = exigerIdentite(req);
    idOuIntrouvable(restaurantId, 'RESTAURANT_INTROUVABLE');
    const v = new Verificateur();
    const nom = v.texte('nom', corps?.nom, 100);
    const telephone = v.telephone('telephone', corps?.telephone);
    v.verifier();
    return this.livreurs.ajouterAuRestaurant(
      identite,
      restaurantId,
      { nom, telephone },
      correlation(req),
    );
  }

  @Get('restaurants/:restaurantId/collaborations')
  collaborationsDuRestaurant(
    @Req() req: Request,
    @Param('restaurantId') restaurantId: string,
    @Query('statut') statut: unknown,
  ) {
    const identite = exigerIdentite(req);
    idOuIntrouvable(restaurantId, 'RESTAURANT_INTROUVABLE');
    const v = new Verificateur();
    const s = statut === undefined ? undefined : v.parmi('statut', statut, STATUTS_COLLABORATION);
    v.verifier();
    return this.livreurs.collaborationsDuRestaurant(identite, restaurantId, s);
  }

  @Post('collaborations/:collaborationId/statut')
  @HttpCode(200)
  changerCollaboration(
    @Req() req: Request,
    @Param('collaborationId') id: string,
    @Body() corps: Corps,
  ) {
    const identite = exigerIdentite(req);
    idOuIntrouvable(id, 'COLLABORATION_INTROUVABLE');
    const v = new Verificateur();
    const statut = v.parmi<StatutCollaboration>('statut', corps?.statut, STATUTS_COLLABORATION);
    const motif = v.texteOptionnel('motif', corps?.motif, 300);
    v.verifier();
    return this.livreurs.changerStatutCollaboration(identite, id, statut, motif, correlation(req));
  }

  @Get('admin/livreurs')
  listerAdmin(@Req() req: Request, @Query('statut') statut: unknown) {
    const identite = exigerIdentite(req);
    const v = new Verificateur();
    const s =
      statut === undefined ? undefined : v.parmi<StatutLivreur>('statut', statut, STATUTS_LIVREUR);
    v.verifier();
    return this.livreurs.listerAdmin(identite, s);
  }

  @Post('admin/livreurs/:livreurId/decision')
  @HttpCode(200)
  decider(@Req() req: Request, @Param('livreurId') livreurId: string, @Body() corps: Corps) {
    const identite = exigerIdentite(req);
    idOuIntrouvable(livreurId, 'LIVREUR_INTROUVABLE');
    const v = new Verificateur();
    const decision = v.parmi<StatutLivreur>('decision', corps?.decision, [
      'valide',
      'refuse',
      'suspendu',
    ]);
    const motif = v.texteOptionnel('motif', corps?.motif, 300);
    v.verifier();
    return this.livreurs.decider(identite, livreurId, decision, motif, correlation(req));
  }
}

@Controller()
export class CoursesController {
  constructor(private readonly courses: CoursesService) {}

  @Get('commandes/:commandeId/course')
  pourCommande(@Req() req: Request, @Param('commandeId') commandeId: string) {
    const identite = exigerIdentite(req);
    return this.courses.lirePourCommande(
      identite,
      idOuIntrouvable(commandeId, 'COURSE_INTROUVABLE'),
    );
  }

  @Get('livreurs/moi/courses')
  mesCourses(
    @Req() req: Request,
    @Query('restaurantId') restaurantId: unknown,
    @Query('enCours') enCours: unknown,
  ) {
    const identite = exigerIdentite(req);
    const v = new Verificateur();
    const r = restaurantId === undefined ? undefined : v.uuid('restaurantId', restaurantId);
    const e = booleen(v, 'enCours', enCours);
    v.verifier();
    return this.courses.mesCourses(identite, {
      ...(r ? { restaurantId: r } : {}),
      ...(e !== undefined ? { enCours: e } : {}),
    });
  }

  @Post('courses/:courseId/attribution')
  @HttpCode(200)
  attribuer(@Req() req: Request, @Param('courseId') courseId: string, @Body() corps: Corps) {
    const identite = exigerIdentite(req);
    idOuIntrouvable(courseId, 'COURSE_INTROUVABLE');
    const v = new Verificateur();
    const livreurId = v.uuid('livreurId', corps?.livreurId);
    v.verifier();
    return this.courses.attribuer(identite, courseId, livreurId, correlation(req));
  }

  @Post('courses/:courseId/statut')
  @HttpCode(200)
  changerStatut(@Req() req: Request, @Param('courseId') courseId: string, @Body() corps: Corps) {
    const identite = exigerIdentite(req);
    idOuIntrouvable(courseId, 'COURSE_INTROUVABLE');
    const v = new Verificateur();
    const statut = v.parmi<StatutCourse>('statut', corps?.statut, STATUTS_COURSE);
    let codeRemise: string | undefined;
    if (corps?.codeRemise !== undefined) {
      if (typeof corps.codeRemise !== 'string' || !/^[0-9]{4}$/.test(corps.codeRemise)) {
        v.invalide('codeRemise', '4 chiffres attendus');
      } else codeRemise = corps.codeRemise;
    }
    const especes =
      corps?.especesEncaissees === undefined
        ? undefined
        : v.entier('especesEncaissees', corps.especesEncaissees, 0, 10_000_000);
    v.verifier();
    return this.courses.changerStatut(
      identite,
      courseId,
      statut,
      {
        ...(codeRemise ? { codeRemise } : {}),
        ...(especes !== undefined ? { especesEncaissees: especes } : {}),
      },
      correlation(req),
    );
  }

  @Post('courses/:courseId/remise')
  @HttpCode(200)
  confirmerRemise(@Req() req: Request, @Param('courseId') courseId: string) {
    const identite = exigerIdentite(req);
    return this.courses.confirmerRemise(
      identite,
      idOuIntrouvable(courseId, 'COURSE_INTROUVABLE'),
      correlation(req),
    );
  }

  @Put('courses/:courseId/position')
  @HttpCode(204)
  async envoyerPosition(
    @Req() req: Request,
    @Param('courseId') courseId: string,
    @Body() corps: Corps,
  ) {
    const identite = exigerIdentite(req);
    idOuIntrouvable(courseId, 'COURSE_INTROUVABLE');
    const v = new Verificateur();
    const lat = v.nombre('lat', corps?.lat, -90, 90);
    const lng = v.nombre('lng', corps?.lng, -180, 180);
    v.verifier();
    await this.courses.envoyerPosition(identite, courseId, { lat, lng });
  }

  @Post('courses/:courseId/code/reinitialisation')
  @HttpCode(200)
  reinitialiser(@Req() req: Request, @Param('courseId') courseId: string) {
    const identite = exigerIdentite(req);
    return this.courses.reinitialiserCode(
      identite,
      idOuIntrouvable(courseId, 'COURSE_INTROUVABLE'),
      correlation(req),
    );
  }
}

/** Avertissements et primes du livreur ; l'admin examine les raisons de ses retards. */
@Controller()
export class PonctualiteController {
  constructor(private readonly ponctualite: PonctualiteService) {}

  @Get('livreurs/moi/ponctualite')
  moi(@Req() req: Request) {
    return this.ponctualite.pourLivreur(exigerIdentite(req));
  }

  @Post('avertissements/:avertissementId/raison')
  @HttpCode(200)
  contester(@Req() req: Request, @Param('avertissementId') id: string, @Body() corps: Corps) {
    const identite = exigerIdentite(req);
    const v = new Verificateur();
    const motif = v.parmi('motif', corps?.motif, MOTIFS_EXCUSE);
    const description = v.texteOptionnel('description', corps?.description, 500);
    if (motif === 'autre' && !description) v.invalide('description', 'requise pour autre');
    v.verifier();
    return this.ponctualite.contester(
      identite,
      idOuIntrouvable(id, 'AVERTISSEMENT_INTROUVABLE'),
      { motif, ...(description ? { description } : {}) },
      correlation(req),
    );
  }

  @Get('admin/avertissements')
  lister(@Req() req: Request, @Query('contestes') contestes: unknown) {
    const identite = exigerIdentite(req);
    const v = new Verificateur();
    const c = booleen(v, 'contestes', contestes) ?? false;
    v.verifier();
    return this.ponctualite.lister(identite, c);
  }

  @Post('admin/avertissements/:avertissementId/decision')
  @HttpCode(200)
  trancher(@Req() req: Request, @Param('avertissementId') id: string, @Body() corps: Corps) {
    const identite = exigerIdentite(req);
    const v = new Verificateur();
    const decision = v.parmi('decision', corps?.decision, ['annule', 'maintenu'] as const);
    v.verifier();
    return this.ponctualite.trancher(
      identite,
      idOuIntrouvable(id, 'AVERTISSEMENT_INTROUVABLE'),
      decision === 'annule',
      correlation(req),
    );
  }
}

/** Livraisons qui se passent mal : signalement du livreur, réclamation du client, décision de l'admin. */
@Controller()
export class LitigesController {
  constructor(private readonly litiges: LitigesService) {}

  @Post('courses/:courseId/probleme')
  @HttpCode(200)
  signaler(@Req() req: Request, @Param('courseId') courseId: string, @Body() corps: Corps) {
    const identite = exigerIdentite(req);
    idOuIntrouvable(courseId, 'COURSE_INTROUVABLE');
    const v = new Verificateur();
    const type = v.parmi('type', corps?.type, TYPES_PROBLEME);
    const photoUrl = photoPlateforme(v, corps?.photoUrl);
    if (!photoUrl) v.invalide('photoUrl', 'photo requise');
    const p = (corps?.position ?? {}) as Record<string, unknown>;
    const position = {
      lat: v.nombre('position.lat', p.lat, -90, 90),
      lng: v.nombre('position.lng', p.lng, -180, 180),
    };
    const especes =
      corps?.especesEncaissees === undefined
        ? undefined
        : v.entier('especesEncaissees', corps.especesEncaissees, 0, 10_000_000);
    v.verifier();
    return this.litiges.signalerProbleme(
      identite,
      courseId,
      {
        type,
        photoUrl: photoUrl!,
        position,
        ...(especes !== undefined ? { especesEncaissees: especes } : {}),
      },
      correlation(req),
    );
  }

  @Post('commandes/:commandeId/reclamation')
  reclamer(@Req() req: Request, @Param('commandeId') commandeId: string, @Body() corps: Corps) {
    const identite = exigerIdentite(req);
    idOuIntrouvable(commandeId, 'COURSE_INTROUVABLE');
    const v = new Verificateur();
    const motif = v.parmi('motif', corps?.motif, MOTIFS_RECLAMATION);
    const description = v.texteOptionnel('description', corps?.description, 500);
    if (motif === 'autre' && !description) v.invalide('description', 'requise pour autre');
    const photoUrl = photoPlateforme(v, corps?.photoUrl);
    v.verifier();
    return this.litiges.reclamer(
      identite,
      commandeId,
      { motif, ...(description ? { description } : {}), ...(photoUrl ? { photoUrl } : {}) },
      correlation(req),
    );
  }

  @Get('admin/reclamations')
  lister(@Req() req: Request, @Query('statut') statut: unknown) {
    const identite = exigerIdentite(req);
    const v = new Verificateur();
    const s = statut === undefined ? undefined : v.parmi('statut', statut, STATUTS_RECLAMATION);
    v.verifier();
    return this.litiges.listerReclamations(identite, s);
  }

  @Post('admin/reclamations/:reclamationId/decision')
  @HttpCode(200)
  trancher(@Req() req: Request, @Param('reclamationId') id: string, @Body() corps: Corps) {
    const identite = exigerIdentite(req);
    idOuIntrouvable(id, 'RECLAMATION_INTROUVABLE');
    const v = new Verificateur();
    const decision = v.parmi('decision', corps?.decision, ['acceptee', 'refusee'] as const);
    const reponse = v.texteOptionnel('reponse', corps?.reponse, 500);
    const rembourser = booleen(v, 'rembourser', corps?.rembourser) ?? false;
    const retirerGain = booleen(v, 'retirerGain', corps?.retirerGain) ?? false;
    v.verifier();
    return this.litiges.trancher(
      identite,
      id,
      { decision, rembourser, retirerGain, ...(reponse ? { reponse } : {}) },
      correlation(req),
    );
  }
}
