# Microcks Agentic Toolkit

La boîte à outils d'un dépôt de contrats d'API qui s'améliore seul. Chaque API du dépôt a son contrat OpenAPI et ses
exemples [Microcks](https://microcks.io) (APIExamples), rangés dans `apis/<api>/`. Deux niveaux proposent de meilleurs
jeux de données, toujours par une pull request relue, et Microcks juge tout ce qui entre.

```mermaid
flowchart LR
  repo[apis/<br/>OpenAPI + APIExamples] --> l1[Niveau 1<br/>déterministe]
  l1 --> l2[Niveau 2<br/>agent]
  l2 --> checks[Lint puis Microcks]
  l1 --> checks
  checks --> pr[PR relue<br/>une par API]
  pr -->|fusion| repo
```

Chaque API a **un seul fichier d'exemples** que les deux niveaux et les personnes partagent :
`apis/<api>/<api>.examples.yaml`, nommé d'après le dossier de l'API.

- **Niveau 1** : la commande `foundry generate` d'[API Foundry](https://github.com/sebastiendegodez/api-foundry), à un
  commit épinglé, propose des exemples reproductibles et un manifeste des trous. Il n'ajoute à
  `apis/<api>/<api>.examples.yaml` que les exemples qu'aucun fichier d'exemples de l'API ne nomme encore, sans jamais
  réécrire un exemple déjà là (celui d'une personne ou de l'agent). Il n'invente aucune valeur qu'il ne sait pas
  résoudre.
- **Niveau 2** : un agent améliore ce même fichier sur place : il rend les exemples cohérents entre opérations, relie
  chaque erreur à la requête qui la provoque et remplace les valeurs génériques. Sa PR porte le label `ai-generated`.
  Ses [règles](prompts/improve-examples-rules.md) sont les mêmes en CI et en local.

Les autres fichiers APIExamples qu'une personne a déjà rangés dans `apis/<api>/` (un `examples.yaml` par exemple)
comptent toujours pour les contrôles et l'import dans Microcks ; aucun niveau ne les modifie.
- **Contrôles**, avant chaque PR et sur chaque PR : le lint (Spectral avec le
  [ruleset Microcks](https://github.com/microcks/microcks-spectral-ruleset), schémas Microcks), puis Microcks, qui
  importe l'API dans une instance éphémère et teste le mock contre le contrat.

## Brancher dans un dépôt de contrats

| | GitHub (github.com, GHE.com) | Azure DevOps | En local |
| --- | --- | --- | --- |
| Contrôles d'une PR (lint puis Microcks) | workflow réutilisable | template | script |
| Niveau 1 | workflow réutilisable | template | script |
| Niveau 2 | agent gh-aw hérité | non | skill (Claude Code, Copilot CLI) |

Les fichiers à copier sont dans [examples/consumer/](examples/consumer/) ; le pas-à-pas, les réglages et les secrets
dans **[docs/brancher.md](docs/brancher.md)**. Le dépôt
[microcks-agentic-workflow](https://github.com/SebastienDegodez/microcks-agentic-workflow) en est la démonstration.

## Lancer les tests

```bash
npm ci
FOUNDRY_BIN=/chemin/vers/foundry GH_AW_BIN=gh-aw npx cucumber-js
```

Les scénarios sont dans [features/](features/), sur des contrats d'exemple copiés dans `features/fixtures/`. Ceux
marqués `@microcks` lancent un Microcks avec Docker.
