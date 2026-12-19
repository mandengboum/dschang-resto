import { Logger, Module } from '@nestjs/common';
import { VERIFICATEUR_JETON, VerificateurNonConfigure } from './verificateur-jeton.js';
import { clePubliqueDepuisPem, VerificateurJwt } from './verificateur-jwt.js';

// Jetons d'accès de Comptes, vérifiés avec JWT_CLE_PUBLIQUE (voir .env.example).
// Sans clé, aucun jeton n'est accepté : les routes protégées répondent 401.
@Module({
  providers: [
    {
      provide: VERIFICATEUR_JETON,
      useFactory: () => {
        const pem = process.env.JWT_CLE_PUBLIQUE;
        if (pem) return new VerificateurJwt(clePubliqueDepuisPem(pem));
        new Logger('Auth').warn('JWT_CLE_PUBLIQUE absente : aucun jeton ne sera accepté.');
        return new VerificateurNonConfigure();
      },
    },
  ],
  exports: [VERIFICATEUR_JETON],
})
export class AuthModule {}
