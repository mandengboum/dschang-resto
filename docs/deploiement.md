# Déploiement de la démo (hébergement gratuit Render)

## Principe

L'offre gratuite de Render donne des services web de 512 Mo qui s'endorment après 15 min sans trafic
(réveil en 1 min environ), 750 heures par mois et par espace de travail. Un service gratuit ne peut pas
recevoir de trafic du réseau privé. Six services séparés se réveilleraient donc chacun leur tour, ce qui n'est pas viable.

On déploie donc **une seule image** (`infra/render/Dockerfile`) qui contient toute la plateforme :

- `nats-server` (JetStream) en processus enfant, sur `127.0.0.1:4222` ;
- chaque service NestJS de `services/*` dans son propre _worker thread_ (`infra/render/lanceur.mjs`), avec son propre
  `PORT` (3001 à 3005) et sa propre `DATABASE_URL` ; ils se parlent en `localhost` ;
- la passerelle sur le port public fourni par Render.

Mesuré en local : passerelle + Restaurants + NATS ≈ 75 Mo. Un nouveau service dans `services/` est pris en compte
automatiquement s'il a son port dans `lanceur.mjs`.

| Élément          | Outil gratuit                                              | Limite à connaître                                                                |
| ---------------- | ---------------------------------------------------------- | --------------------------------------------------------------------------------- |
| Application      | Render, service web gratuit (Docker)                       | s'endort après 15 min, réveil ≈ 1 min                                             |
| PostgreSQL       | Neon, offre gratuite (une base par service dans un projet) | 1 Go, s'endort après 5 min (réveil en quelques centaines de ms)                   |
| Redis            | Render Key Value gratuit                                   | en mémoire : vidé à chaque redémarrage                                            |
| NATS             | dans le conteneur                                          | événements en transit perdus au redémarrage (les données restent dans PostgreSQL) |
| HTTPS et domaine | Render (`https://dschang-resto.onrender.com`)              | —                                                                                 |

La base PostgreSQL gratuite de Render n'est **pas** utilisée, car elle expire au bout de 30 jours.

## Mise en place (une seule fois, par MB)

1. **Neon** : créer un compte sur <https://neon.com> (sans carte), puis un projet `dschang-resto` en région Europe (Francfort).
   Dans l'éditeur SQL du projet, exécuter le contenu de `infra/postgres/init/01-databases.sql` (création des 5 bases).
   Copier la chaîne de connexion (bouton _Connect_), de la forme
   `postgresql://utilisateur:motdepasse@ep-xxx.eu-central-1.aws.neon.tech/neondb?sslmode=require`.
2. **Render** : créer un compte sur <https://render.com> avec GitHub (sans carte), puis _New → Blueprint_ et choisir
   le dépôt `dschang-resto`. Render lit `render.yaml` et crée le service web et le Key Value.
   À la question `DATABASE_URL_BASE`, coller la chaîne Neon. Le lanceur remplace `neondb` par le nom de chaque service.
3. Attendre le premier déploiement, puis ouvrir `https://dschang-resto.onrender.com/health`.

Ensuite, chaque fusion dans `main` redéploie automatiquement.

## Secrets

Le dépôt est public : **aucun secret dans le code**. Les secrets (clé privée JWT de Comptes, clés de l'agrégateur de
paiement…) s'ajoutent dans Render → service `dschang-resto` → _Environment_. Le lanceur transmet toutes les variables
d'environnement à tous les services.

## Pour la démo

Ouvrir `/health` une minute avant de commencer, pour réveiller le service.
