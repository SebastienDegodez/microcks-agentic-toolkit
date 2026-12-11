# language: fr
Fonctionnalité: Le lint vérifie la forme des contrats et des fichiers d'exemples, avant Microcks
  Pour qu'aucun fichier mal formé n'arrive jusqu'à Microcks ni dans une pull request,
  le lint vérifie chaque contrat avec Spectral et le ruleset Microcks, et chaque fichier APIExamples ou APIMetadata
  contre le schéma Microcks v1alpha1.

  Scénario: une API bien formée passe le lint
    Étant donné un dépôt dont l'API "customer-accounts" a déjà des exemples écrits à la main
    Quand le lint s'exécute
    Alors le lint de "customer-accounts" est réussi

  Scénario: un fichier d'exemples hors du schéma Microcks est refusé en nommant le fichier
    Étant donné un dépôt dont l'API "customer-accounts" a un fichier d'exemples dont un exemple n'a pas de réponse
    Quand le lint s'exécute
    Alors le lint de "customer-accounts" est en échec
    Et le lint nomme le fichier "apis/customer-accounts/examples.yaml"

  Scénario: un contrat qui n'est pas de l'OpenAPI valide est refusé
    Étant donné un dépôt dont l'API "broken" a un contrat sans chemins
    Quand le lint s'exécute
    Alors le lint de "broken" est en échec
    Et le lint nomme le fichier "apis/broken/openapi.yaml"

  Scénario: une convention Microcks manquante est signalée sans bloquer
    Étant donné un dépôt dont l'API "claims-and-contracts" n'a qu'un contrat
    Quand le lint s'exécute
    Alors le lint de "claims-and-contracts" est réussi
    Et le lint signale la règle Microcks "microcks-examples-in-response-content" sur "apis/claims-and-contracts/openapi.yaml"

  Scénario: Microcks ne juge pas une API que le lint refuse
    Étant donné un dépôt dont l'API "broken" a un contrat sans chemins
    Quand les contrôles s'exécutent
    Alors les contrôles sont en échec
    Et Microcks n'a pas été lancé

  Scénario: deux fichiers APIMetadata qui fixent le dispatcher d'une même opération sont refusés
    Étant donné un dépôt dont l'API "customer-accounts" a déjà des exemples écrits à la main
    Et dont une personne a écrit le fichier "apis/customer-accounts/metadata.yaml" :
      """
      apiVersion: mocks.microcks.io/v1alpha1
      kind: APIMetadata
      metadata:
        name: Customer accounts
        version: "1.0.0"
      operations:
        GET /customers/by-siren/{siren}:
          dispatcher: FALLBACK
          dispatcherRules: |-
            {"dispatcher": "URI_PARTS", "dispatcherRules": "siren", "fallback": "unknown-999999999"}
      """
    Quand le lint s'exécute
    Alors le lint de "customer-accounts" est en échec
    Et le lint nomme le fichier "apis/customer-accounts/metadata.yaml"
