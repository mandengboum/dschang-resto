// Contrôle des variables du serveur en ligne, avant de lancer les services : corrige les erreurs de copie sans
// ambiguïté et donne tous les problèmes d'un coup. Les messages ne contiennent jamais la valeur d'une variable.
import { createPrivateKey, createPublicKey } from 'node:crypto';

// Une clé privée Ed25519 en PKCS#8 fait toujours 48 octets et commence par les mêmes : on la retrouve même si les
// tirets, les guillemets ou les retours à la ligne ont été abîmés en la collant.
const CLE_ED25519 = /MC4CAQAwBQYDK2VwBCIEI[A-Za-z0-9+/]{43}/;

const pem = (cle, type) => cle.export({ type, format: 'pem' }).toString().trim();

/** Retire ce qui reste souvent d'un copier-coller : espaces, « NOM= » devant, guillemets autour. */
const nettoyer = (nom, valeur) =>
  valeur
    .trim()
    .replace(new RegExp(`^${nom}=`), '')
    .replace(/^(["'])([\s\S]*)\1$/, '$2')
    .trim();

/** @returns {{ env: Record<string, string>, problemes: string[], avis: string[] }} */
export function verifierConfiguration(source) {
  const env = Object.fromEntries(Object.entries(source).map(([n, v]) => [n, nettoyer(n, v ?? '')]));
  const problemes = [];
  const avis = [];

  const url = env.MONGODB_URL;
  if (!url) problemes.push("MONGODB_URL est vide : coller l'adresse MongoDB Atlas");
  else if (!/^mongodb(\+srv)?:\/\//.test(url))
    problemes.push('MONGODB_URL doit commencer par mongodb+srv://');
  else if (/[<>]/.test(url))
    problemes.push('MONGODB_URL contient < ou > : mettre le vrai mot de passe, sans ces signes');

  const cle = (env.JWT_CLE_PRIVEE ?? '').replace(/\\n|\s/g, '').match(CLE_ED25519);
  if (cle) {
    const privee = createPrivateKey({
      key: Buffer.from(cle[0], 'base64'),
      format: 'der',
      type: 'pkcs8',
    });
    env.JWT_CLE_PRIVEE = pem(privee, 'pkcs8');
    // Déduite de la clé privée : les deux vont toujours ensemble.
    env.JWT_CLE_PUBLIQUE = pem(createPublicKey(privee), 'spki');
  } else
    problemes.push(
      `JWT_CLE_PRIVEE est ${env.JWT_CLE_PRIVEE ? 'incomplète ou fausse' : 'vide'} : recopier toute la ligne de .env.serveur`,
    );

  const secrets = ['CODES_SMS_SECRET', 'LIVRAISONS_CLE_CODE'];
  if ((env.PAIEMENTS_FOURNISSEUR || 'simulateur') === 'simulateur')
    secrets.push('PAIEMENTS_SIMULATEUR_SECRET');
  for (const nom of secrets)
    if (!env[nom]) problemes.push(`${nom} est vide : recopier la ligne de .env.serveur`);

  const origines = (env.CORS_ORIGINES ?? '').split(',').filter((o) => o.trim());
  if (origines.some((o) => !/^https?:\/\/[^/\s]+$/.test(o.trim())))
    avis.push(
      "CORS_ORIGINES n'est pas une adresse de site : le site sera refusé. Exemple : https://mandengboum.github.io",
    );
  if (env.SEED_DEMO === 'true')
    avis.push('SEED_DEMO=true crée des comptes dont le mot de passe est public : mettre false');
  return { env, problemes, avis };
}

/** Explique une erreur de connexion à MongoDB Atlas. */
export function expliquerMongo(erreur) {
  const texte = `${erreur?.name} ${erreur?.message}`;
  if (/bad auth|authentication failed/i.test(texte))
    return "MongoDB refuse l'utilisateur ou le mot de passe de MONGODB_URL (Atlas > Database Access)";
  if (/ENOTFOUND|querySrv/i.test(texte))
    return "l'adresse du cluster dans MONGODB_URL n'existe pas : la recopier depuis Atlas > Connect > Drivers";
  if (/ServerSelection|ETIMEDOUT|ECONNREFUSED|tls|ssl/i.test(texte))
    return 'MongoDB ne répond pas : dans Atlas > Network Access, autoriser 0.0.0.0/0';
  return `MongoDB : ${erreur?.name}`;
}
