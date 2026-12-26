import { Body, Controller, Get, Headers, HttpCode, Patch, Post } from '@nestjs/common';
import { ErreurMetier } from '../commun/erreurs.js';
import * as v from '../commun/validation.js';
import { ComptesService } from '../domaine/comptes.service.js';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** `X-Utilisateur-Id` est posé par la passerelle après vérification du jeton (le service n'est pas exposé). */
function utilisateurId(entete?: string): string {
  if (!entete || !UUID.test(entete)) throw new ErreurMetier('NON_AUTHENTIFIE');
  return entete;
}

@Controller('moi')
export class MoiController {
  constructor(private readonly comptes: ComptesService) {}

  @Get()
  lire(@Headers('x-utilisateur-id') id?: string) {
    return this.comptes.lireProfil(utilisateurId(id));
  }

  @Patch()
  modifier(@Body() corps: unknown, @Headers('x-utilisateur-id') id?: string) {
    const uid = utilisateurId(id);
    const c = v.corpsObjet(corps ?? {});
    return this.comptes.modifierProfil(uid, {
      nom: v.texteFacultatif(c, 'nom', 100),
      langue: v.langueFacultative(c),
      telephone: v.telephoneEffacable(c),
      photoUrl: v.photoEffacable(c),
      quartier: v.quartierEffacable(c),
      adresse: v.texteEffacable(c, 'adresse', 200),
    });
  }

  /** Devenir aussi restaurateur (ou client) ; renvoie une session avec le nouveau rôle. */
  @Post('roles')
  @HttpCode(200)
  ajouterRole(@Body() corps: unknown, @Headers('x-utilisateur-id') id?: string) {
    const uid = utilisateurId(id);
    const c = v.corpsObjet(corps ?? {});
    if (c.role !== 'restaurateur' && c.role !== 'client')
      throw new ErreurMetier('VALIDATION', { champ: 'role' });
    return this.comptes.ajouterMonRole(uid.toLowerCase(), c.role);
  }
}
