import { Body, Controller, Get, HttpCode, Param, Post, Query, Req, Res } from '@nestjs/common';
import type { ModeCommande, ModePaiement, StatutCommande } from '@resto/contracts';
import type { Request, Response } from 'express';
import type { LigneSaisie } from '../domaine/prix.js';
import { estStatut, STATUTS_COMMANDE } from '../domaine/statuts.js';
import { ErreurMetier } from '../http/erreurs.js';
import { exigerIdentite } from '../http/identite.js';
import { estUuid, Verificateur } from '../http/validation.js';
import { Idempotence, rejouer } from '../idempotence/idempotence.js';
import { CommandesService, type DemandeCommande } from './commandes.service.js';
import type { Livraison } from './depot.js';

const MODES: readonly ModeCommande[] = ['sur_place', 'emporter', 'livraison'];
const MODES_PAIEMENT: readonly ModePaiement[] = ['especes', 'mobile_money'];
const LIGNES_MAX = 50;

function idOuIntrouvable(id: string, code: 'RESTAURANT_INTROUVABLE' | 'COMMANDE_INTROUVABLE') {
  if (!estUuid(id)) throw new ErreurMetier(code);
  return id.toLowerCase();
}

const correlation = (req: Request) => req.header('x-request-id') ?? undefined;

/** Valide le corps `CommandeSaisie` de l'OpenAPI (400 `VALIDATION` avec la liste des champs). */
export function lireCommandeSaisie(corps: Record<string, unknown>): DemandeCommande {
  const v = new Verificateur();
  const restaurantId = v.uuid('restaurantId', corps.restaurantId);
  const mode = v.parmi('mode', corps.mode, MODES);
  const modePaiement = v.parmi('modePaiement', corps.modePaiement, MODES_PAIEMENT);

  const lignes: LigneSaisie[] = [];
  if (!Array.isArray(corps.lignes) || corps.lignes.length < 1 || corps.lignes.length > LIGNES_MAX) {
    v.invalide('lignes', `entre 1 et ${LIGNES_MAX} lignes attendues`);
  } else {
    corps.lignes.forEach((brute: unknown, i) => {
      const l = (brute && typeof brute === 'object' ? brute : {}) as Record<string, unknown>;
      const note = v.texteOptionnel(`lignes[${i}].note`, l.note, 200);
      lignes.push({
        platId: v.uuid(`lignes[${i}].platId`, l.platId),
        quantite: v.entier(`lignes[${i}].quantite`, l.quantite, 1, 50),
        ...(note ? { note } : {}),
      });
    });
  }

  let livraison: Livraison | undefined;
  if (mode === 'livraison') {
    const b = corps.livraison;
    if (!b || typeof b !== 'object') {
      v.invalide('livraison', 'requis pour le mode livraison');
    } else {
      const l = b as Record<string, unknown>;
      const indications = v.texteOptionnel('livraison.indications', l.indications, 300);
      livraison = {
        quartier: v.texte('livraison.quartier', l.quartier, 100),
        adresse: v.texte('livraison.adresse', l.adresse, 300),
        ...(indications ? { indications } : {}),
        telephone: v.telephone('livraison.telephone', l.telephone),
      };
      if (l.position !== undefined && l.position !== null) {
        const p = (typeof l.position === 'object' ? l.position : {}) as Record<string, unknown>;
        livraison.position = {
          lat: v.nombre('livraison.position.lat', p.lat, -90, 90),
          lng: v.nombre('livraison.position.lng', p.lng, -180, 180),
        };
      }
    }
  }
  const table = v.texteOptionnel('table', corps.table, 20);
  const bonId =
    corps.bonId === undefined || corps.bonId === null ? undefined : v.uuid('bonId', corps.bonId);
  v.verifier();
  return {
    restaurantId,
    mode,
    modePaiement,
    lignes,
    ...(livraison ? { livraison } : {}),
    ...(table ? { table } : {}),
    ...(bonId ? { bonId } : {}),
  };
}

/** `style: form, explode: false` : `?statut=recue,acceptee` ; on accepte aussi le paramètre répété. */
function lireStatuts(v: Verificateur, statut: unknown): StatutCommande[] | undefined {
  if (statut === undefined) return undefined;
  const valeurs = (Array.isArray(statut) ? statut : [statut]).flatMap((s) => String(s).split(','));
  const statuts = valeurs.map((s) => s.trim()).filter(Boolean) as StatutCommande[];
  if (!statuts.every(estStatut)) v.invalide('statut', 'statuts de commande attendus');
  return statuts;
}

@Controller()
export class CommandesController {
  constructor(
    private readonly service: CommandesService,
    private readonly idempotence: Idempotence,
  ) {}

  @Post('commandes')
  async passer(
    @Req() req: Request,
    @Res({ passthrough: true }) res: Response,
    @Body() corps: Record<string, unknown> | undefined,
  ) {
    const identite = exigerIdentite(req);
    const reponse = await this.idempotence.executer(
      identite.utilisateurId,
      req.header('idempotency-key'),
      corps ?? {},
      async () => {
        const demande = lireCommandeSaisie(corps ?? {});
        const commande = await this.service.passer(identite, demande, correlation(req));
        return { statut: 201, corps: commande };
      },
    );
    const finale = rejouer(reponse);
    res.status(finale.statut);
    return finale.corps;
  }

  @Get('commandes')
  mesCommandes(
    @Req() req: Request,
    @Query('page') page: unknown,
    @Query('taillePage') taille: unknown,
  ) {
    const identite = exigerIdentite(req);
    const v = new Verificateur();
    const p = page === undefined ? 1 : v.entier('page', page, 1, 100_000);
    const t = taille === undefined ? 20 : v.entier('taillePage', taille, 1, 50);
    v.verifier();
    return this.service.listerMesCommandes(identite, p, t);
  }

  // Avant `commandes/:commandeId`, qui prendrait « especes » pour un id.
  @Get('commandes/especes')
  especes(@Req() req: Request) {
    return this.service.etatEspeces(exigerIdentite(req));
  }

  @Get('bons')
  mesBons(@Req() req: Request) {
    return this.service.mesBons(exigerIdentite(req));
  }

  @Get('commandes/:commandeId')
  lire(@Req() req: Request, @Param('commandeId') commandeId: string) {
    const identite = exigerIdentite(req);
    return this.service.lire(identite, idOuIntrouvable(commandeId, 'COMMANDE_INTROUVABLE'));
  }

  @Post('commandes/:commandeId/statut')
  async changerStatut(
    @Req() req: Request,
    @Res({ passthrough: true }) res: Response,
    @Param('commandeId') commandeId: string,
    @Body() corps: Record<string, unknown> | undefined,
  ) {
    const identite = exigerIdentite(req);
    idOuIntrouvable(commandeId, 'COMMANDE_INTROUVABLE');
    const v = new Verificateur();
    const statut = v.parmi('statut', corps?.statut, STATUTS_COMMANDE);
    const motif = v.texteOptionnel('motif', corps?.motif, 300);
    const preparation =
      corps?.preparationMinutes === undefined || statut !== 'acceptee'
        ? undefined
        : v.entier('preparationMinutes', corps.preparationMinutes, 5, 120);
    v.verifier();
    res.status(200);
    return this.service.changerStatut(
      identite,
      commandeId.toLowerCase(),
      statut,
      motif,
      correlation(req),
      preparation,
    );
  }

  @Post('commandes/:commandeId/preparation')
  @HttpCode(200)
  ajouterTemps(
    @Req() req: Request,
    @Param('commandeId') commandeId: string,
    @Body() corps: Record<string, unknown> | undefined,
  ) {
    const identite = exigerIdentite(req);
    const id = idOuIntrouvable(commandeId, 'COMMANDE_INTROUVABLE');
    const v = new Verificateur();
    const minutes = v.entier('minutes', corps?.minutes, 5, 60);
    v.verifier();
    return this.service.ajouterTemps(identite, id, minutes, correlation(req));
  }

  @Get('admin/commandes')
  commandesAdmin(
    @Req() req: Request,
    @Query('statut') statut: unknown,
    @Query('restaurantId') restaurantId: unknown,
    @Query('du') du: unknown,
    @Query('au') au: unknown,
    @Query('page') page: unknown,
    @Query('taillePage') taille: unknown,
  ) {
    const identite = exigerIdentite(req);
    const v = new Verificateur();
    const statuts = lireStatuts(v, statut);
    const r = restaurantId === undefined ? undefined : v.uuid('restaurantId', restaurantId);
    const d = du === undefined ? undefined : v.date('du', du);
    const a = au === undefined ? undefined : v.date('au', au);
    if (d && a && d > a) v.invalide('au', 'doit suivre du');
    const p = page === undefined ? 1 : v.entier('page', page, 1, 100_000);
    const t = taille === undefined ? 20 : v.entier('taillePage', taille, 1, 100);
    v.verifier();
    return this.service.listerCommandesAdmin(
      identite,
      {
        ...(statuts?.length ? { statuts } : {}),
        ...(r ? { restaurantId: r } : {}),
        ...(d ? { du: d } : {}),
        ...(a ? { au: a } : {}),
      },
      p,
      t,
    );
  }

  @Get('restaurants/:restaurantId/commandes')
  commandesDuRestaurant(
    @Req() req: Request,
    @Param('restaurantId') restaurantId: string,
    @Query('statut') statut: unknown,
    @Query('date') date: unknown,
  ) {
    const identite = exigerIdentite(req);
    idOuIntrouvable(restaurantId, 'RESTAURANT_INTROUVABLE');
    const v = new Verificateur();
    const statuts = lireStatuts(v, statut);
    const d = date === undefined ? undefined : v.date('date', date);
    v.verifier();
    return this.service.listerCommandesRestaurant(identite, restaurantId, {
      ...(statuts?.length ? { statuts } : {}),
      ...(d ? { date: d } : {}),
    });
  }
}
