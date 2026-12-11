# language: fr
Fonctionnalité: Le niveau 1 propose des exemples déterministes pour chaque API du dépôt
  Pour qu'un dépôt de contrats s'enrichisse sans IA,
  l'Action du niveau 1 lit chaque contrat de apis/ et propose des APIExamples,
  avec un manifeste des composants repérés pour le niveau 2.

  Scénario: une API sans exemple reçoit une proposition par opération
    Étant donné un dépôt dont l'API "claims-and-contracts" n'a qu'un contrat
    Quand le niveau 1 s'exécute
    Alors une proposition d'APIExamples existe pour "claims-and-contracts"
    Et la proposition couvre l'opération "GET /customers/{customerId}/open-items"
    Et le manifeste liste l'opération "GET /customers/{customerId}/open-items" de "claims-and-contracts"

  Scénario: le manifeste dit ce que le dépôt a déjà et ce qui manque
    Étant donné un dépôt dont l'API "customer-accounts" a déjà des exemples écrits à la main
    Et dont l'API "claims-and-contracts" n'a qu'un contrat
    Quand le niveau 1 s'exécute
    Alors le manifeste compte 5 exemples existants pour "customer-accounts"
    Et le manifeste compte 0 exemple existant pour "claims-and-contracts"
    Et le manifeste signale que "GET /customers/{customerId}/open-items" n'a aucune réponse d'erreur proposée
    Et le manifeste dit que le niveau 1 ajoute 2 exemples à "apis/customer-accounts/customer-accounts.examples.yaml"

  Scénario: même contrat et même graine donnent les mêmes fichiers
    Étant donné un dépôt dont l'API "pastry" n'a qu'un contrat
    Quand le niveau 1 s'exécute deux fois
    Alors les deux propositions pour "pastry" sont identiques octet pour octet

  Scénario: un contrat illisible est refusé sans rien proposer pour lui
    Étant donné un dépôt dont l'API "broken" a un contrat qui n'est pas de l'OpenAPI
    Et dont l'API "claims-and-contracts" n'a qu'un contrat
    Quand le niveau 1 s'exécute
    Alors le niveau 1 échoue en nommant l'API "broken"
    Et aucune proposition n'existe pour "broken"
    Et une proposition d'APIExamples existe pour "claims-and-contracts"

  Scénario: le niveau 1 prépare une branche par API dont la proposition change le dépôt
    Étant donné un dépôt git dont l'API "claims-and-contracts" n'a qu'un contrat
    Et dont l'API "customer-accounts" a déjà des exemples écrits à la main
    Quand le niveau 1 s'exécute
    Et le niveau 1 prépare ses branches
    Alors la branche "level-1/claims-and-contracts" ajoute "apis/claims-and-contracts/claims-and-contracts.examples.yaml"
    Et le fichier proposé commence par "# Proposed by API Foundry (level 1), review needed."
    Et la branche "level-1/claims-and-contracts" ne touche aucun autre fichier

  Scénario: une proposition déjà fusionnée ne prépare plus de branche
    Étant donné un dépôt git dont l'API "claims-and-contracts" a déjà fusionné la proposition du niveau 1
    Quand le niveau 1 s'exécute
    Et le niveau 1 prépare ses branches
    Alors aucune branche n'est préparée pour "claims-and-contracts"

  Scénario: le niveau 1 ajoute à un <api>.examples.yaml existant sans écraser l'exemple d'une personne
    Étant donné un dépôt git dont l'API "customer-accounts" n'a qu'un contrat
    Et dont une personne a écrit le fichier "apis/customer-accounts/customer-accounts.examples.yaml" :
      """
      # Written by a person: the nominal case of our sales demo.
      apiVersion: mocks.microcks.io/v1alpha1
      kind: APIExamples
      metadata:
        name: Customer accounts
        version: "1.0.0"
      operations:
        GET /customers/by-siren/{siren}:
          nominal:
            request:
              parameters:
                siren: "100000001"
            response:
              status: "200"
              mediaType: application/json
              body:
                customerId: C-1001
                siren: "100000001"
                name: Boulangerie Les Délices du Port
                segment: TPE
                customerSince: "2015-04-01"
                declaredHeadcount: 8
      """
    Quand le niveau 1 s'exécute
    Et le niveau 1 prépare ses branches
    Alors la branche "level-1/customer-accounts" modifie "apis/customer-accounts/customer-accounts.examples.yaml"
    Et le fichier proposé commence par "# Written by a person: the nominal case of our sales demo."
    Et le fichier proposé garde tel quel l'exemple "nominal" de "GET /customers/by-siren/{siren}" écrit par la personne
    Et le fichier proposé contient l'exemple "declared-error-404" de "GET /customers/by-siren/{siren}"
    Et la branche "level-1/customer-accounts" ne touche aucun autre fichier

  Scénario: le niveau 1 ajoute les opérations qui manquent à un <api>.examples.yaml existant
    Étant donné un dépôt git dont l'API "pastry" n'a qu'un contrat
    Et dont une personne a écrit le fichier "apis/pastry/pastry.examples.yaml" :
      """
      apiVersion: mocks.microcks.io/v1alpha1
      kind: APIExamples
      metadata:
        name: API Pastry - 2.0
        version: 2.0.0
      operations:
        GET /pastry/{name}:
          # Our best seller.
          nominal:
            request:
              parameters:
                name: Millefeuille
              headers:
                Accept: application/json
            response:
              status: "200"
              mediaType: application/json
              body:
                name: Millefeuille
                description: Delicieux Millefeuille pas calorique du tout
                size: L
                price: 4.4
                status: available
      """
    Quand le niveau 1 s'exécute
    Et le niveau 1 prépare ses branches
    Alors la branche "level-1/pastry" modifie "apis/pastry/pastry.examples.yaml"
    Et le fichier proposé garde tel quel l'exemple "nominal" de "GET /pastry/{name}" écrit par la personne
    Et le fichier proposé contient l'exemple "nominal" de "GET /pastry"
    Et le fichier proposé contient l'exemple "nominal" de "PATCH /pastry/{name}"
    Et l'exemple "nominal" de "PATCH /pastry/{name}" du fichier proposé demande "application/json" par l'en-tête Accept

  Scénario: un exemple qu'une personne a corrigé après la fusion n'est pas reproposé
    Étant donné un dépôt git dont l'API "claims-and-contracts" a déjà fusionné la proposition du niveau 1
    Et une personne a remplacé "customerId-1" par "C-1001" dans "apis/claims-and-contracts/claims-and-contracts.examples.yaml"
    Quand le niveau 1 s'exécute
    Et le niveau 1 prépare ses branches
    Alors aucune branche n'est préparée pour "claims-and-contracts"

  Scénario: un exemple qu'un autre fichier d'exemples de l'API nomme déjà n'est pas reproposé
    Étant donné un dépôt git dont l'API "claims-and-contracts" n'a qu'un contrat
    Et dont une personne a écrit le fichier "apis/claims-and-contracts/examples.yaml" :
      """
      apiVersion: mocks.microcks.io/v1alpha1
      kind: APIExamples
      metadata:
        name: Claims and contracts
        version: "1.0.0"
      operations:
        GET /customers/{customerId}/open-items:
          nominal:
            request:
              parameters:
                customerId: C-1001
            response:
              status: "200"
              mediaType: application/json
              body:
                customerId: C-1001
                openClaims:
                  - claimId: CLM-2024-0001
                    type: WATER_DAMAGE
                    amount: 1250.5
                    status: OPEN
                    litigation: false
                unpaidPremiums: 0
                pendingTermination: false
      """
    Quand le niveau 1 s'exécute
    Et le niveau 1 prépare ses branches
    Alors aucune branche n'est préparée pour "claims-and-contracts"

  Scénario: une opération qui répond en plusieurs types de média demande le sien par l'en-tête Accept
    Étant donné un dépôt dont l'API "pastry" n'a qu'un contrat
    Quand le niveau 1 s'exécute
    Alors l'exemple "nominal" de "GET /pastry/{name}" demande "application/json" par l'en-tête Accept
    Et l'exemple "nominal" de "GET /pastry" n'a pas d'en-tête Accept

  @microcks
  Scénario: Microcks accepte la proposition d'une opération qui répond en JSON et en XML
    Étant donné un dépôt dont l'API "pastry" n'a qu'un contrat
    Et le niveau 1 a ajouté sa proposition pour "pastry" au dépôt
    Quand Microcks juge le dépôt
    Alors le jugement de "pastry" est réussi
