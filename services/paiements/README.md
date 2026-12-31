# Service Paiements

Port 3005, base `paiements`. Mobile Money (MTN, Orange) en mode test au sprint 1 ; les espèces sont gérées par Commandes.

## Routes (relayées par la passerelle sous `/api/v1`)

| Route                                        | Accès                            | Rôle                                                                                                                                  |
| -------------------------------------------- | -------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------- |
| `POST /paiements`                            | client, `Idempotency-Key` requis | Lit le montant chez Commandes (`commandes.commande.montant`), crée le paiement `en_attente`, lance la demande chez l'agrégateur. 202. |
| `GET /paiements/{id}`                        | client propriétaire, admin       | État du paiement ; 404 pour les autres.                                                                                               |
| `POST /paiements/notifications/{agregateur}` | public, signature                | Rappel de l'agrégateur. Signature vérifiée sur le corps brut, traitement idempotent.                                                  |

## Fonctionnement

- Un paiement porte sur une commande (`commandeId`) ou une réservation (`reservationId`, montant lu par `reservations.reservation.montant`, événements `paiements.reservation.*`).
- Le montant vient toujours de Commandes ou de Réservations, jamais du client. Seul le numéro masqué (`6****0123`) est conservé.
- Une commande n'a jamais deux paiements actifs (index unique partiel). Après un échec, le client peut réessayer.
- Événements `paiements.paiement.initie`, `.reussi`, `.echoue`, `.rembourse` écrits dans une collection `outbox` dans la même transaction, puis publiés sur le flux JetStream `PAIEMENTS` (`Nats-Msg-Id` = `id` de l'enveloppe).
- Une notification ne change qu'un paiement `en_attente` : rejouée, elle est ignorée et rien n'est republié. Un montant notifié différent du montant attendu fait échouer le paiement (`MONTANT_INCOHERENT`).
- Rattrapage toutes les 30 s : un paiement en attente depuis plus d'une minute est relu chez l'agrégateur (`lireStatut`) ; au-delà de 15 min il échoue (`DELAI_DEPASSE`).

## Remboursements

- Le service écoute `commandes.commande.statut_change`. Une commande `refusee` ou `annulee` est notée dans `commandes_closes` ; son paiement réussi, présent ou à venir, est alors remboursé du montant entier (table `remboursements`, un seul par paiement).
- Réservations : Paiements ne décide rien, il rembourse à la demande (`reservations.reservation.a_rembourser`).
- Traitement tout de suite, puis toutes les 30 s. Une réponse perdue est retentée avec la même référence ; seul un échec confirmé par l'agrégateur ouvre une nouvelle référence. Les essais s'espacent jusqu'à 6 h et ne s'arrêtent jamais : surveiller les journaux « Remboursement … à retenter » et la colonne `raison`.
- **CamPay** n'a pas de remboursement : c'est un retrait (`POST /api/withdraw/`) vers le numéro relu dans la transaction d'origine. **Notch Pay** : `POST /refunds`, après lecture des remboursements déjà créés pour ce paiement.
- La commission n'intervient pas ici : voir Avis et rapports.

## Versements aux livreurs

- Le service écoute `livraisons.gain.a_verser` et envoie le montant sur le compte Mobile Money du livreur, relu par `livraisons.livreur.compte`. Un seul document `versements` par course (`_id` = id de la course) : un événement rejoué ne paie jamais deux fois.
- Mêmes garanties que les remboursements : même référence après une réponse perdue, nouvelle référence seulement après un échec confirmé, essais espacés de 30 s à 6 h, sans abandon. Numéro absent : revérifié toutes les 5 minutes.
- Les primes de ponctualité (`livraisons.prime.a_verser`) suivent le même chemin, `_id` = id de la prime, et publient `paiements.prime.reussi` ou `.echoue`.
- Résultat publié : `paiements.versement.reussi`, ou `.echoue` au premier blocage (le livreur est prévenu une fois).
- **CamPay** : retrait `POST /api/withdraw/`, `external_reference` unique. **Notch Pay** : pas de versement, faute de garantie contre le double envoi dans sa documentation ; les gains restent en attente. **Simulateur** : un numéro finissant par 0 échoue.

## Simulateur (sprint 1)

Un numéro finissant par 0 échoue (`REFUS_OPERATEUR`), sinon réussite après 5 s. Le simulateur rappelle réellement `POST /paiements/notifications/simulateur` avec `X-Signature: sha256=<hex>` (HMAC-SHA256 du corps brut, secret `PAIEMENTS_SIMULATEUR_SECRET`). Corps : `{ reference, referenceMarchand, statut, raison?, montant }`.

Limite connue, acceptable en mode test : l'état du simulateur est en mémoire. Si le service redémarre pendant les 5 s d'attente, la notification est perdue et le rattrapage fait échouer le paiement (`REFERENCE_INCONNUE`). Le client relance alors un paiement : après un échec, un nouvel essai est toujours possible.

## Agrégateurs réels

`PAIEMENTS_FOURNISSEUR` choisit l'agrégateur des nouveaux paiements ; tout agrégateur dont les clés sont présentes traite ses rappels (`src/fournisseurs/registre.ts`). Clés et mise en place : [docs/configuration.md](../../docs/configuration.md).

- **CamPay** (`campay.ts`) : jeton `POST /api/token/`, débit `POST /api/collect/` (`external_reference` = id du paiement, numéro sans `+`), statut `GET /api/transaction/{reference}/`. Rappel en GET ou POST, champ `signature` = JWT HS256 signé avec `CAMPAY_CLE_WEBHOOK`. La passerelle relaie `GET /paiements/notifications/{agregateur}` sans jeton.
- **Notch Pay** (`notchpay.ts`) : `POST /payments` (référence marchande = id du paiement) puis `POST /payments/{reference}` avec `cm.mtn` ou `cm.orange`. Webhook signé `X-Notch-Signature` (HMAC-SHA256 du corps brut, `NOTCHPAY_HASH_WEBHOOK`).

Un nouvel agrégateur : implémenter `FournisseurPaiement` (`initier`, `verifierNotification`, `lireStatut`, `rembourser`, `lireStatutRemboursement`), l'ajouter au registre et à `FOURNISSEURS` (`config.ts`). Rien d'autre ne change.

## Variables

| Variable                      | Défaut                                                            |
| ----------------------------- | ----------------------------------------------------------------- |
| `PORT`                        | `3005`                                                            |
| `MONGODB_URL`                 | `mongodb://localhost:27017/?directConnection=true`                |
| `REDIS_URL`                   | `redis://localhost:6379`                                          |
| `NATS_URL`                    | `nats://localhost:4222`                                           |
| `PAIEMENTS_FOURNISSEUR`       | `simulateur` (`campay`, `notchpay`)                               |
| `PAIEMENTS_SIMULATEUR_SECRET` | requis avec le simulateur                                         |
| `CAMPAY_*`, `NOTCHPAY_*`      | voir docs/configuration.md                                        |
| `PAIEMENTS_URL_PUBLIQUE`      | `http://localhost:3005` (adresse où le service se joint lui-même) |

## Tests

`pnpm --filter @resto/paiements test`. Les tests MongoDB tournent quand `MONGODB_URL` est défini (CI, ou `pnpm infra:up` en local) ; ils travaillent dans la base `paiements_test`, jamais dans `paiements`.
