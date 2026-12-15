import { Module } from '@nestjs/common';
import { VERIFICATEUR_JETON, VerificateurNonConfigure } from './verificateur-jeton.js';

// Fil Comptes : remplacer `useClass` par la vraie implémentation JWT.
@Module({
  providers: [{ provide: VERIFICATEUR_JETON, useClass: VerificateurNonConfigure }],
  exports: [VERIFICATEUR_JETON],
})
export class AuthModule {}
