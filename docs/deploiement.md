# Mettre le serveur en ligne (Render)

## La démo reste en ligne

Le site <https://mandengboum.github.io/dschang-resto/> est hébergé par GitHub, pas par le serveur. Il fonctionne en
**démo** (données simulées) tant que la variable GitHub `API_URL` est vide, que le serveur existe ou non.

Quand `API_URL` est remplie, la publication vérifie d'abord que le serveur répond, qu'il lit sa base et qu'il accepte
les appels du site (`infra/outils/verifier-serveur.sh`) :

- **tout répond** : le site passe aux vraies données ;
- **quelque chose manque** : la publication s'arrête et le site déjà en ligne ne change pas.

Pour revenir à la démo : supprimer la variable `API_URL`, puis relancer la publication (étape 5).

## Principe

Une **seule image** (`infra/serveur/Dockerfile`) contient toute la plateforme, pour tenir dans un seul service gratuit :

- `nats-server` (événements) et `redis-server` (codes de connexion en cours), joignables seulement dans le conteneur ;
- chaque service NestJS de `services/*` dans son propre _worker thread_ (`infra/serveur/lanceur.mjs`), ports 3001 à 3008, regroupé
  en un fichier (`infra/serveur/regrouper.mjs`) pour démarrer vite ;
- la passerelle, seule ouverte au public, sur `PORT`.

| Élément          | Outil                                                 | Limite à connaître                                                                     |
| ---------------- | ----------------------------------------------------- | -------------------------------------------------------------------------------------- |
| Serveur          | Render, offre gratuite                                | 512 Mo, 0,1 processeur, s'endort après 15 min sans visite, voir « Limites »            |
| Base de données  | MongoDB Atlas, cluster gratuit (une base par service) | 0,5 Go, 100 opérations par seconde, en pause après 30 jours sans connexion             |
| Photos et vidéos | Cloudinary, offre gratuite                            | sans clé, elles vont dans MongoDB et remplissent ses 0,5 Go                            |
| E-mails          | Brevo ou Resend                                       | SMTP (Gmail) est [bloqué sur l'offre gratuite](https://render.com/docs/free) de Render |
| Site             | GitHub Pages                                          | —                                                                                      |

## Mise en place, une seule fois

### 1. Créer la base MongoDB Atlas

Suivre [configuration.md](configuration.md#base-de-données-mongodb) : cluster gratuit à Francfort, un utilisateur avec un
mot de passe long, accès réseau `0.0.0.0/0` (l'adresse de Render change). Garder l'adresse `mongodb+srv://…`.

### 2. Préparer les variables, sur votre PC

```bash
git pull
pnpm env:serveur
```

La commande écrit `.env.serveur` : elle génère les secrets, reprend les clés externes déjà présentes dans votre `.env`,
affiche le mot de passe administrateur et dit ce qui manque. Ouvrir le fichier et compléter au moins `MONGODB_URL`. Il
contient des secrets : ne jamais l'envoyer ni le mettre sur GitHub (git l'ignore). Le garder : relancer la commande
conserve les mêmes secrets.

### 3. Créer le serveur sur Render

1. Ouvrir <https://dashboard.render.com> et se connecter avec GitHub (aucune carte demandée).
2. **New > Blueprint**, puis **Connect** à côté du dépôt `dschang-resto` et **Deploy Blueprint**. Render lit
   `render.yaml` et crée le service `dschang-resto`. Un premier déploiement en échec est normal : les variables manquent
   encore.
3. Ouvrir ce service, **Environment**, menu **Add variable > Import from .env**, et y mettre le contenu de
   `.env.serveur`.
4. Enregistrer avec **Save, rebuild, and deploy**.

Si un ancien service `dschang-resto` existe déjà dans Render (version PostgreSQL), le supprimer d'abord : il ne sert plus.

### 4. Vérifier le serveur

Ouvrir l'adresse affichée en haut du service, suivie de `/health`, par exemple
`https://dschang-resto.onrender.com/health` : la réponse doit contenir `"status":"ok"`. Sinon, lire **Logs** ; une base
absente ou injoignable y est indiquée.

### 5. Brancher le site

1. Dans GitHub, [Settings > Secrets and variables > Actions > Variables](https://github.com/mandengboum/dschang-resto/settings/variables/actions),
   créer `API_URL` avec `https://<votre-service>.onrender.com/api/v1` (sans `/` à la fin).
2. Lancer [Site web (GitHub Pages)](https://github.com/mandengboum/dschang-resto/actions/workflows/pages.yml), bouton
   **Run workflow**.

Le site ouvre alors sur une base **vide** : se connecter en administrateur, puis inscrire et valider les restaurants.

## Avant d'accueillir de vrais clients

- **E-mails** : avec `EMAIL_FOURNISSEUR=console`, les codes de connexion restent dans le journal de Render et personne
  ne les reçoit. Remplir les clés Brevo ou Resend ([configuration.md](configuration.md)).
- **Paiements** : avec `PAIEMENTS_FOURNISSEUR=simulateur`, une commande est « payée » sans argent réel.
- **Comptes de démo** : laisser `SEED_DEMO=false`. Leurs mots de passe sont publics dans ce dépôt.

## Limites de l'offre gratuite

- **Mise en veille** : après [15 minutes sans visite](https://render.com/docs/free), le serveur s'endort. Au réveil, il
  faut compter 1 à 2 minutes : la première action d'un visiteur peut échouer et devoir être recommencée. Avant une
  présentation, ouvrir `/health` 2 minutes plus tôt.
- **Puissance** : mesuré avec 0,1 processeur et 512 Mo, le serveur démarre en une minute environ, occupe 340 Mo et répond
  à une lecture en 0,1 à 0,6 s ; une connexion par mot de passe prend 4 s.
- **Heures** : 750 h gratuites par mois et par compte, assez pour un seul service allumé en permanence.

C'est suffisant pour tester avec quelques restaurants. Avant d'accueillir de vrais clients, passer le service à une offre
payante : il ne s'endort plus.

## Ce qui est perdu au redémarrage

Le serveur redémarre à chaque déploiement et à chaque réveil.

- **NATS** est stocké dans `/tmp` : les événements publiés mais pas encore traités sont perdus. Les données métier
  restent dans MongoDB, et ce qui n'était pas encore sorti de la collection `outbox` d'un service est publié ensuite.
- **Redis** est vidé : codes de connexion en cours, clés d'idempotence et compteurs de limite de débit. Pour le garder,
  créer un Redis à part et donner son adresse dans `REDIS_URL` ; celui du conteneur ne démarre alors plus.
