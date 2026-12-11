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
    Alors la branche "level-1/claims-and-contracts" ajoute "apis/claims-and-contracts/foundry.examples.yaml"
    Et le fichier proposé commence par "# Proposed by API Foundry (level 1), review needed."
    Et la branche "level-1/claims-and-contracts" ne touche aucun autre fichier

  Scénario: une proposition déjà fusionnée ne prépare plus de branche
    Étant donné un dépôt git dont l'API "claims-and-contracts" a déjà fusionné la proposition du niveau 1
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
