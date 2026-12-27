import { Body, Controller, Headers, HttpCode, Post } from '@nestjs/common';
import { langueDe } from '../commun/erreurs.js';
import * as v from '../commun/validation.js';
import { LIMITES } from '../config.js';
import { ComptesService, type Contexte } from '../domaine/comptes.service.js';

function contexte(acceptLanguage?: string, requestId?: string): Contexte {
  return { langue: langueDe(acceptLanguage), ...(requestId && { correlationId: requestId }) };
}

@Controller('auth')
export class AuthController {
  constructor(private readonly comptes: ComptesService) {}

  @Post('otp/demande')
  @HttpCode(204)
  async demanderCode(@Body() corps: unknown, @Headers('accept-language') al?: string) {
    const c = v.corpsObjet(corps);
    await this.comptes.demanderCode(v.telephone(c), contexte(al));
  }

  @Post('otp/verification')
  @HttpCode(200)
  verifierCode(
    @Body() corps: unknown,
    @Headers('accept-language') al?: string,
    @Headers('x-request-id') rid?: string,
  ) {
    const c = v.corpsObjet(corps);
    return this.comptes.verifierCode(
      {
        telephone: v.telephone(c),
        code: v.codeSms(c),
        nom: v.texteFacultatif(c, 'nom', 100),
        role: v.roleInscription(c),
        conditionsVersion: v.conditionsVersion(c),
      },
      contexte(al, rid),
    );
  }

  @Post('email/demande')
  @HttpCode(204)
  async demanderCodeEmail(@Body() corps: unknown, @Headers('accept-language') al?: string) {
    const c = v.corpsObjet(corps);
    await this.comptes.demanderCodeEmail(v.email(c), contexte(al));
  }

  @Post('email/verification')
  @HttpCode(200)
  verifierCodeEmail(
    @Body() corps: unknown,
    @Headers('accept-language') al?: string,
    @Headers('x-request-id') rid?: string,
  ) {
    const c = v.corpsObjet(corps);
    return this.comptes.verifierCodeEmail(
      {
        email: v.email(c),
        code: v.codeSms(c),
        nom: v.texteFacultatif(c, 'nom', 100),
        telephone: v.telephoneFacultatif(c),
        role: v.roleInscription(c),
        conditionsVersion: v.conditionsVersion(c),
      },
      contexte(al, rid),
    );
  }

  @Post('google')
  @HttpCode(200)
  connecterGoogle(
    @Body() corps: unknown,
    @Headers('accept-language') al?: string,
    @Headers('x-request-id') rid?: string,
  ) {
    const c = v.corpsObjet(corps);
    return this.comptes.connecterGoogle(
      {
        idToken: v.texte(c, 'idToken', 4096),
        role: v.roleInscription(c),
        conditionsVersion: v.conditionsVersion(c),
      },
      contexte(al, rid),
    );
  }

  @Post('inscription')
  @HttpCode(201)
  inscrire(
    @Body() corps: unknown,
    @Headers('accept-language') al?: string,
    @Headers('x-request-id') rid?: string,
  ) {
    const c = v.corpsObjet(corps);
    return this.comptes.inscrire(
      {
        email: v.email(c),
        motDePasse: v.motDePasse(c, LIMITES.LONGUEUR_MOT_DE_PASSE),
        nom: v.texte(c, 'nom', 100),
        telephone: v.telephoneFacultatif(c),
        role: v.roleInscription(c),
        conditionsVersion: v.conditionsVersion(c),
      },
      contexte(al, rid),
    );
  }

  @Post('connexion')
  @HttpCode(200)
  connecter(@Body() corps: unknown) {
    const c = v.corpsObjet(corps);
    return this.comptes.connecter(v.email(c), v.motDePasse(c, 1));
  }

  @Post('rafraichir')
  @HttpCode(200)
  rafraichir(@Body() corps: unknown) {
    const c = v.corpsObjet(corps);
    return this.comptes.rafraichir(v.texte(c, 'jetonRafraichissement', 200));
  }

  @Post('deconnexion')
  @HttpCode(204)
  async deconnecter(@Body() corps: unknown) {
    const c = v.corpsObjet(corps);
    await this.comptes.deconnecter(v.texte(c, 'jetonRafraichissement', 200));
  }
}
