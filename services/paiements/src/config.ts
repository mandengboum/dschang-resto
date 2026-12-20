export interface Config {
  port: number;
  databaseUrl: string;
  redisUrl: string;
  natsUrl: string;
  /** Agrégateur qui reçoit les nouveaux paiements : simulateur | campay | notchpay. */
  fournisseur: string;
  secretSimulateur: string;
  /** URL par laquelle le service se joint lui-même (notifications du simulateur). */
  urlPublique: string;
  campay?: { utilisateur: string; motDePasse: string; cleWebhook: string; urlBase: string };
  notchpay?: { clePublique: string; clePrivee?: string; hashWebhook: string; urlBase: string };
}

export const FOURNISSEURS = ['simulateur', 'campay', 'notchpay'] as const;

/**
 * Lit la configuration (voir .env.example et docs/configuration.md).
 * Un agrégateur réel est chargé dès que ses clés sont présentes, pour traiter ses rappels
 * même s'il n'est plus l'agrégateur actif ; il doit être complet s'il est l'agrégateur actif.
 */
export function lireConfig(env = process.env): Config {
  const port = Number(env.PORT ?? 3005);
  const fournisseur = (env.PAIEMENTS_FOURNISSEUR || 'simulateur').trim().toLowerCase();
  if (!(FOURNISSEURS as readonly string[]).includes(fournisseur))
    throw new Error(`PAIEMENTS_FOURNISSEUR inconnu : ${fournisseur} (${FOURNISSEURS.join(', ')})`);
  const secretSimulateur = env.PAIEMENTS_SIMULATEUR_SECRET ?? '';
  if (fournisseur === 'simulateur' && !secretSimulateur)
    throw new Error('PAIEMENTS_SIMULATEUR_SECRET est requis avec le simulateur');

  const campay =
    env.CAMPAY_UTILISATEUR || env.CAMPAY_MOT_DE_PASSE || fournisseur === 'campay'
      ? {
          utilisateur: env.CAMPAY_UTILISATEUR ?? '',
          motDePasse: env.CAMPAY_MOT_DE_PASSE ?? '',
          cleWebhook: env.CAMPAY_CLE_WEBHOOK ?? '',
          urlBase: env.CAMPAY_URL || 'https://demo.campay.net',
        }
      : undefined;
  const notchpay =
    env.NOTCHPAY_CLE_PUBLIQUE || fournisseur === 'notchpay'
      ? {
          clePublique: env.NOTCHPAY_CLE_PUBLIQUE ?? '',
          ...(env.NOTCHPAY_CLE_PRIVEE ? { clePrivee: env.NOTCHPAY_CLE_PRIVEE } : {}),
          hashWebhook: env.NOTCHPAY_HASH_WEBHOOK ?? '',
          urlBase: env.NOTCHPAY_URL || 'https://api.notchpay.co',
        }
      : undefined;

  return {
    port,
    databaseUrl: env.DATABASE_URL ?? 'postgres://resto:resto_dev@localhost:5432/paiements',
    redisUrl: env.REDIS_URL ?? 'redis://localhost:6379',
    natsUrl: env.NATS_URL ?? 'nats://localhost:4222',
    fournisseur,
    secretSimulateur,
    urlPublique: env.PAIEMENTS_URL_PUBLIQUE ?? `http://localhost:${port}`,
    ...(campay ? { campay } : {}),
    ...(notchpay ? { notchpay } : {}),
  };
}
