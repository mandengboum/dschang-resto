export interface Config {
  port: number;
  databaseUrl: string;
  redisUrl: string;
  natsUrl: string;
  fournisseur: string;
  secretSimulateur: string;
  /** URL par laquelle le service se joint lui-même (notifications du simulateur). */
  urlPublique: string;
}

export function lireConfig(env = process.env): Config {
  const port = Number(env.PORT ?? 3005);
  const secretSimulateur = env.PAIEMENTS_SIMULATEUR_SECRET ?? '';
  if (!secretSimulateur) throw new Error('PAIEMENTS_SIMULATEUR_SECRET est requis');
  return {
    port,
    databaseUrl: env.DATABASE_URL ?? 'postgres://resto:resto_dev@localhost:5432/paiements',
    redisUrl: env.REDIS_URL ?? 'redis://localhost:6379',
    natsUrl: env.NATS_URL ?? 'nats://localhost:4222',
    fournisseur: env.PAIEMENTS_FOURNISSEUR ?? 'simulateur',
    secretSimulateur,
    urlPublique: env.PAIEMENTS_URL_PUBLIQUE ?? `http://localhost:${port}`,
  };
}
