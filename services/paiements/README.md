# Service Paiements

Port 3005, base `paiements`. Mobile Money (MTN, Orange) en mode test au sprint 1 ; les espèces sont gérées par Commandes.

## Routes (relayées par la passerelle sous `/api/v1`)

| Route                                        | Accès                            | Rôle                                                                                                                                  |
| -------------------------------------------- | -------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------- |
| `POST /paiements`                            | client, `Idempotency-Key` requis | Lit le montant chez Commandes (`commandes.commande.montant`), crée le paiement `en_attente`, lance la demande chez l'agrégateur. 202. |
| `GET /paiements/{id}`                        | client propriétaire, admin       | État du paiement ; 404 pour les autres.                                                                                               |
| `POST /paiements/notifications/{agregateur}` | public, signature                | Rappel de l'agrégateur. Signature vérifiée sur le corps brut, traitement idempotent.                                                  |

## Fonctionnement

- Le montant vient toujours de Commandes, jamais du client. Seul le numéro masqué (`6****0123`) est conservé.
- Une commande n'a jamais deux paiements actifs (index unique partiel). Après un échec, le client peut réessayer.
- Événements `paiements.paiement.initie`, `.reussi`, `.echoue` écrits dans une table `outbox` dans la même transaction, puis publiés sur le flux JetStream `PAIEMENTS` (`Nats-Msg-Id` = `id` de l'enveloppe).
- Une notification ne change qu'un paiement `en_attente` : rejouée, elle est ignorée et rien n'est republié. Un montant notifié différent du montant attendu fait échouer le paiement (`MONTANT_INCOHERENT`).
- Rattrapage toutes les 30 s : un paiement en attente depuis plus d'une minute est relu chez l'agrégateur (`lireStatut`) ; au-delà de 15 min il échoue (`DELAI_DEPASSE`).

## Simulateur (sprint 1)

Un numéro finissant par 0 échoue (`REFUS_OPERATEUR`), sinon réussite après 5 s. Le simulateur rappelle réellement `POST /paiements/notifications/simulateur` avec `X-Signature: sha256=<hex>` (HMAC-SHA256 du corps brut, secret `PAIEMENTS_SIMULATEUR_SECRET`). Corps : `{ reference, referenceMarchand, statut, raison?, montant }`.

Limite connue, acceptable en mode test : l'état du simulateur est en mémoire. Si le service redémarre pendant les 5 s d'attente, la notification est perdue et le rattrapage fait échouer le paiement (`REFERENCE_INCONNUE`). Le client relance alors un paiement : après un échec, un nouvel essai est toujours possible.

## Brancher un agrégateur réel (sprint 3)

Implémenter `FournisseurPaiement` (`src/fournisseurs/fournisseur-paiement.ts`) : `initier`, `verifierNotification`, `lireStatut`. L'enregistrer dans `src/main.ts` et le choisir par `PAIEMENTS_FOURNISSEUR`. Rien d'autre ne change.

## Variables

| Variable                      | Défaut                                                            |
| ----------------------------- | ----------------------------------------------------------------- |
| `PORT`                        | `3005`                                                            |
| `DATABASE_URL`                | `postgres://resto:resto_dev@localhost:5432/paiements`             |
| `REDIS_URL`                   | `redis://localhost:6379`                                          |
| `NATS_URL`                    | `nats://localhost:4222`                                           |
| `PAIEMENTS_FOURNISSEUR`       | `simulateur`                                                      |
| `PAIEMENTS_SIMULATEUR_SECRET` | requis                                                            |
| `PAIEMENTS_URL_PUBLIQUE`      | `http://localhost:3005` (adresse où le service se joint lui-même) |

## Tests

`pnpm --filter @resto/paiements test`. Les tests PostgreSQL tournent quand `TEST_DATABASE_URL` (ou `DATABASE_URL`, comme en CI) est défini (CI, ou `pnpm infra:up` en local) ; ils créent puis suppriment une base temporaire.
