# @resto/contracts

Contrats partagés entre la passerelle, les services et l'application Flutter. Tenu par le fil « Architecture et backlog » (lead technique) : toute modification passe par une PR relue par le lead.

- `openapi/api-v1.yaml` : API REST de la passerelle (`/api/v1`). L'app Flutter peut générer son client à partir de ce fichier.
- `src/evenements.ts` : sujets NATS, charges utiles (`ChargesUtiles`) et requêtes internes (`RequetesInternes`).
- `src/domaine.ts` : statuts et machines à états (commandes, réservations).
- `src/common.ts` : types communs, format des erreurs, calcul de la commission.

Vérifier le contrat REST : `npx @redocly/cli lint packages/contracts/openapi/api-v1.yaml`.

Voir aussi [docs/architecture.md](../../docs/architecture.md).
