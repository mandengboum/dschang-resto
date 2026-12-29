import { Injectable, Logger, OnModuleDestroy } from '@nestjs/common';
import { createClient } from 'redis';

/** Compteur à fenêtre fixe : renvoie le nombre d'appels pour `cle` dans la fenêtre en cours. */
export interface Limiteur {
  compter(cle: string, fenetreSecondes: number): Promise<number>;
}

export const LIMITEUR = Symbol('LIMITEUR');

/** Limites par adresse IP sur la connexion et le mot de passe (règle 2 de docs/architecture.md). */
export const LIMITES_AUTH: ReadonlyArray<{ motif: RegExp; max: number; fenetreSecondes: number }> =
  [
    // Chaque demande envoie un SMS ou un e-mail : limite stricte (Comptes limite aussi par numéro).
    {
      motif: /^\/auth\/(otp|email)\/demande$/,
      max: Number(process.env.LIMITE_OTP ?? 5),
      fenetreSecondes: 600,
    },
    { motif: /^\/auth\//, max: Number(process.env.LIMITE_AUTH ?? 30), fenetreSecondes: 60 },
    // Une session volée ne doit pas servir à deviner le mot de passe actuel.
    { motif: /^\/moi\/mot-de-passe$/, max: 10, fenetreSecondes: 900 },
  ];

export class LimiteurMemoire implements Limiteur {
  private readonly compteurs = new Map<string, { n: number; fin: number }>();

  async compter(cle: string, fenetreSecondes: number) {
    const maintenant = Date.now();
    const c = this.compteurs.get(cle);
    if (!c || c.fin <= maintenant) {
      if (this.compteurs.size > 10_000) this.purger(maintenant);
      this.compteurs.set(cle, { n: 1, fin: maintenant + fenetreSecondes * 1000 });
      return 1;
    }
    return ++c.n;
  }

  private purger(maintenant: number) {
    for (const [cle, c] of this.compteurs) if (c.fin <= maintenant) this.compteurs.delete(cle);
  }
}

/** Redis si REDIS_URL est défini (compteur partagé entre instances), sinon ou si Redis est indisponible, en mémoire. */
@Injectable()
export class LimiteurRedis implements Limiteur, OnModuleDestroy {
  private readonly logger = new Logger('Limiteur');
  private readonly secours = new LimiteurMemoire();
  private readonly client = process.env.REDIS_URL
    ? createClient({
        url: process.env.REDIS_URL,
        socket: { reconnectStrategy: (n) => Math.min(n * 500, 5000) },
      })
    : undefined;

  constructor() {
    this.client?.on('error', (e: Error) => this.logger.warn(`Redis : ${e.message}`));
    this.client?.connect().catch(() => undefined);
  }

  async compter(cle: string, fenetreSecondes: number) {
    if (!this.client?.isReady) return this.secours.compter(cle, fenetreSecondes);
    const k = `limite:${cle}`;
    const [n] = (await this.client.multi().incr(k).expire(k, fenetreSecondes, 'NX').exec()) as [
      number,
      unknown,
    ];
    return n;
  }

  async onModuleDestroy() {
    if (this.client?.isOpen) await this.client.quit();
  }
}
