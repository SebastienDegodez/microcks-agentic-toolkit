# language: fr
Fonctionnalité: Le juge de l'agent n'accepte que les fichiers d'exemples et de métadonnées de chaque API
  Pour que l'agent du niveau 2 ne change jamais un contrat, un fichier APIMetadata ni un fichier d'exemples
  qu'une personne a écrit à part, chaque branche qu'il veut livrer ne peut changer que apis/<api>/<api>.examples.yaml et
  apis/<api>/<api>.metadata.yaml (où il écrit un dispatcher),
  avant même le lint et Microcks.

  Plan du Scénario: une branche de l'agent qui touche un autre fichier est refusée sans lancer Microcks
    Étant donné un dépôt git dont l'API "customer-accounts" a déjà des exemples écrits à la main
    Et l'agent veut livrer une branche "examples/customer-accounts" qui change "<fichier>"
    Quand le juge de l'agent s'exécute
    Alors le juge de l'agent est en échec
    Et le juge de l'agent nomme le fichier "<fichier>"
    Et Microcks n'a pas jugé la branche

    Exemples:
      | fichier                                    |
      | apis/customer-accounts/openapi.yaml        |
      | apis/customer-accounts/metadata.yaml       |
      | apis/customer-accounts/examples.yaml       |
      | apis/customer-accounts/ai.examples.yaml    |

  @microcks
  Scénario: une branche de l'agent qui ne change que <api>.examples.yaml passe le lint puis Microcks
    Étant donné un dépôt git dont l'API "customer-accounts" a déjà des exemples écrits à la main
    Et l'agent veut livrer une branche "examples/customer-accounts" qui écrit "apis/customer-accounts/customer-accounts.examples.yaml" :
      """
      apiVersion: mocks.microcks.io/v1alpha1
      kind: APIExamples
      metadata:
        name: Customer accounts
        version: "1.0.0"
      operations:
        GET /customers/by-siren/{siren}:
          bakery-in-brest:
            request:
              parameters:
                siren: "100000005"
            response:
              status: "200"
              mediaType: application/json
              body:
                customerId: C-1005
                siren: "100000005"
                name: Boulangerie du Château
                segment: TPE
                customerSince: "2018-06-01"
                declaredHeadcount: 5
      """
    Quand le juge de l'agent s'exécute
    Alors le juge de l'agent est réussi

  @microcks
  Scénario: une branche de l'agent qui entoure de FALLBACK le dispatcher de <api>.metadata.yaml passe le lint puis Microcks
    Étant donné un dépôt git dont l'API "customer-accounts" a déjà des exemples écrits à la main
    Et l'agent veut livrer une branche "examples/customer-accounts" qui écrit "apis/customer-accounts/customer-accounts.metadata.yaml" :
      """
      apiVersion: mocks.microcks.io/v1alpha1
      kind: APIMetadata
      metadata:
        name: Customer accounts
        version: "1.0.0"
      operations:
        "GET /customers/by-siren/{siren}":
          dispatcher: FALLBACK
          dispatcherRules: |-
            {"dispatcher": "URI_PARTS", "dispatcherRules": "siren", "fallback": "unknown-999999999"}
      """
    Quand le juge de l'agent s'exécute
    Alors le juge de l'agent est réussi

  Scénario: les commits que l'agent ajoute à sa pull request ouverte sont jugés, même si la copie n'a pas sa branche
    Étant donné un dépôt git dont l'API "customer-accounts" a déjà des exemples écrits à la main
    Et la pull request de l'agent "examples/customer-accounts-1a2b" est ouverte sur origin
    Et l'agent veut ajouter à "examples/customer-accounts-1a2b" un commit qui change "apis/customer-accounts/openapi.yaml"
    Quand le juge de l'agent s'exécute depuis une copie de main seule
    Alors le juge de l'agent est en échec
    Et le juge de l'agent nomme le fichier "apis/customer-accounts/openapi.yaml"

  @microcks
  Scénario: les commits que l'agent ajoute à sa pull request ouverte passent le lint puis Microcks
    Étant donné un dépôt git dont l'API "customer-accounts" a déjà des exemples écrits à la main
    Et la pull request de l'agent "examples/customer-accounts-1a2b" est ouverte sur origin
    Et l'agent veut ajouter à "examples/customer-accounts-1a2b" un commit qui change "apis/customer-accounts/customer-accounts.examples.yaml"
    Quand le juge de l'agent s'exécute depuis une copie de main seule
    Alors le juge de l'agent est réussi
