import { Body, Controller, Get, HttpCode, Param, Post, Put, Query, Req } from '@nestjs/common';
import type { StatutCollaboration, StatutCourse, StatutLivreur } from '@resto/contracts';
import type { Request } from 'express';
import { STATUTS_COLLABORATION, STATUTS_COURSE, STATUTS_LIVREUR } from '../domaine/statuts.js';
import { joursInclus } from '../domaine/temps.js';
import { CoursesService } from '../metier/courses.service.js';
import { LivreursService } from '../metier/livreurs.service.js';
import { ErreurMetier, type CodeErreur } from './erreurs.js';
import { exigerIdentite } from './identite.js';
import { estUuid, Verificateur } from './validation.js';

const MOYENS = ['moto', 'velo', 'pied', 'voiture'] as const;
const PERIODE_MAX_JOURS = 366;
type Corps = Record<string, unknown> | undefined;

const correlation = (req: Request) => req.header('x-request-id') ?? undefined;

function idOuIntrouvable(id: string, code: CodeErreur): string {
  if (!estUuid(id)) throw new ErreurMetier(code);
  return id;
}

function estUrl(v: unknown): boolean {
  if (typeof v !== 'string' || v.length > 500) return false;
  try {
    return ['http:', 'https:'].includes(new URL(v).protocol);
  } catch {
    return false;
  }
}

function booleen(v: Verificateur, nom: string, brut: unknown): boolean | undefined {
  if (brut === undefined) return undefined;
  if (brut === 'true' || brut === true) return true;
  if (brut === 'false' || brut === false) return false;
  v.invalide(nom, 'true ou false attendu');
  return undefined;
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
    const piece = corps?.pieceIdentiteUrl;
    if (piece !== undefined && piece !== '' && !estUrl(piece))
      v.invalide('pieceIdentiteUrl', 'URL http(s) attendue');
    const moyen = corps?.moyen === undefined ? undefined : v.parmi('moyen', corps.moyen, MOYENS);
    v.verifier();
    return this.livreurs.inscrire(
      identite,
      {
        nom,
        telephone,
        ...(typeof piece === 'string' && piece ? { pieceIdentiteUrl: piece } : {}),
        ...(moyen ? { moyen } : {}),
      },
      correlation(req),
    );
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
    const v = new Verificateur();
    const d = v.date('du', du);
    const a = v.date('au', au);
    v.verifier();
    const jours = joursInclus(d, a);
    if (jours < 1) throw new ErreurMetier('VALIDATION', { champs: { au: 'doit suivre du' } });
    if (jours > PERIODE_MAX_JOURS) {
      throw new ErreurMetier('VALIDATION', {
        champs: { au: `${PERIODE_MAX_JOURS} jours au plus` },
      });
    }
    return this.livreurs.gains(identite, d, a);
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
