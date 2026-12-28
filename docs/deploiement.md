# Mettre le serveur en ligne (Railway)

## La démo reste en ligne

Le site <https://mandengboum.github.io/dschang-resto/> est hébergé par GitHub, pas par le serveur. Il fonctionne en
**démo** (données simulées) tant que la variable GitHub `API_URL` est vide, que le serveur existe ou non.

Quand `API_URL` est remplie, la publication vérifie d'abord que le serveur répond, qu'il lit sa base et qu'il accepte
les appels du site (`infra/outils/verifier-serveur.sh`) :

- **tout répond** : le site passe aux vraies données ;
- **quelque chose manque** : la publication s'arrête et le site déjà en ligne ne change pas.

Pour revenir à la démo : supprimer la variable `API_URL`, puis relancer la publication (étape 5).

## Principe

Une **seule image** (`infra/serveur/Dockerfile`) contient toute la plateforme, pour ne payer qu'un petit service :

- `nats-server` (événements) et `redis-server` (codes de connexion en cours), joignables seulement dans le conteneur ;
- chaque service NestJS de `services/*` dans son propre _worker thread_ (`infra/serveur/lanceur.mjs`), ports 3001 à 3008 ;
- la passerelle, seule ouverte au public, sur `PORT`.

| Élément          | Outil                                                 | Limite à connaître                                                                                           |
| ---------------- | ----------------------------------------------------- | ------------------------------------------------------------------------------------------------------------ |
| Serveur          | Railway, offre gratuite                               | 512 Mo de mémoire et [5 $ d'usage par mois](https://docs.railway.com/pricing/plans.md), voir « Coût »        |
| Base de données  | MongoDB Atlas, cluster gratuit (une base par service) | 0,5 Go, 100 opérations par seconde, en pause après 30 jours sans connexion                                   |
| Photos et vidéos | Cloudinary, offre gratuite                            | sans clé, elles vont dans MongoDB et remplissent ses 0,5 Go                                                  |
| E-mails          | Brevo ou Resend                                       | SMTP (Gmail) est [réservé à l'offre Pro](https://docs.railway.com/networking/outbound-networking) de Railway |
| Site             | GitHub Pages                                          | —                                                                                                            |

## Mise en place, une seule fois

### 1. Créer la base MongoDB Atlas

Suivre [configuration.md](configuration.md#base-de-données-mongodb) : cluster gratuit à Francfort, un utilisateur avec un
mot de passe long, accès réseau `0.0.0.0/0` (l'adresse de Railway change). Garder l'adresse `mongodb+srv://…`.

### 2. Préparer les variables, sur votre PC

```bash
git pull
pnpm env:railway
```

La commande écrit `.env.railway` : elle génère les secrets, reprend les clés externes déjà présentes dans votre `.env`,
affiche le mot de passe administrateur et dit ce qui manque. Ouvrir le fichier et compléter au moins `MONGODB_URL`. Il
contient des secrets : ne jamais l'envoyer ni le mettre sur GitHub (git l'ignore). Le garder : relancer la commande
conserve les mêmes secrets.

### 3. Créer le serveur sur Railway

1. Créer un compte sur <https://railway.com> **avec GitHub**. Un compte non vérifié a un
   [accès réseau limité](https://docs.railway.com/pricing/free-plan) qui peut empêcher de joindre MongoDB.
2. Créer un projet à partir du dépôt GitHub `dschang-resto`. Un premier déploiement en échec est normal : les variables
   manquent encore.
3. Ouvrir le service, onglet **Variables > RAW Editor**, coller tout le contenu de `.env.railway`, puis valider avec
   **Deploy**. `RAILWAY_DOCKERFILE_PATH` indique à Railway quelle image construire.
4. Dans **Settings**, ajouter un contrôle de santé (_healthcheck_) HTTP sur `/health`, et générer un domaine public
   (_Generate Domain_, port `3000`).

Ne pas ajouter de `railway.json` : Railway a
[abandonné ce format](https://docs.railway.com/config-as-code) pour les nouveaux services.

### 4. Vérifier le serveur

Ouvrir `https://<votre-domaine>.up.railway.app/health` : la réponse doit contenir `"status":"ok"`. Sinon, lire le journal
du déploiement ; une base absente ou injoignable y est indiquée.

### 5. Brancher le site

1. Dans GitHub, [Settings > Secrets and variables > Actions > Variables](https://github.com/mandengboum/dschang-resto/settings/variables/actions),
   créer `API_URL` avec `https://<votre-domaine>.up.railway.app/api/v1` (sans `/` à la fin).
2. Lancer [Site web (GitHub Pages)](https://github.com/mandengboum/dschang-resto/actions/workflows/pages.yml), bouton
   **Run workflow**.

Le site ouvre alors sur une base **vide** : se connecter en administrateur, puis inscrire et valider les restaurants.

## Avant d'accueillir de vrais clients

- **E-mails** : avec `EMAIL_FOURNISSEUR=console`, les codes de connexion restent dans le journal de Railway et personne
  ne les reçoit. Remplir les clés Brevo ou Resend ([configuration.md](configuration.md)).
- **Paiements** : avec `PAIEMENTS_FOURNISSEUR=simulateur`, une commande est « payée » sans argent réel.
- **Comptes de démo** : laisser `SEED_DEMO=false`. Leurs mots de passe sont publics dans ce dépôt.

## Coût

Mesuré sur l'image complète, sans visiteur : 370 à 400 Mo de mémoire et 4 % d'un processeur. Aux
[tarifs de Railway](https://docs.railway.com/pricing/plans.md) (10 $ par Go et 20 $ par processeur, par mois), cela fait
**4,50 à 5 $ par mois** : c'est tout juste couvert par les 5 $ offerts, et un vrai trafic les dépassera. Surveiller
_Usage_ dans Railway et prévoir l'offre payante avant l'ouverture. Le serveur interroge sa base en continu : la mise en
veille de Railway (_Serverless_) ne se déclenche donc pas.

## Ce qui est perdu au redémarrage

Le serveur redémarre à chaque déploiement.

- **NATS** est stocké dans `/tmp` : les événements publiés mais pas encore traités sont perdus. Les données métier
  restent dans MongoDB, et ce qui n'était pas encore sorti de la collection `outbox` d'un service est publié ensuite.
- **Redis** est vidé : codes de connexion en cours, clés d'idempotence et compteurs de limite de débit. Pour le garder,
  créer un Redis à part et donner son adresse dans `REDIS_URL` ; celui du conteneur ne démarre alors plus.
