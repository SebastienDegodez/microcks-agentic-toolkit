# language: fr
Fonctionnalité: Microcks juge les exemples du dépôt
  Pour que rien d'invalide n'entre dans le dépôt, qu'il vienne du niveau 1 ou de l'agent,
  chaque API est importée dans un Microcks éphémère avec tous ses fichiers d'exemples,
  puis Microcks teste son propre mock contre le contrat.

  @microcks
  Scénario: des exemples conformes au contrat passent
    Étant donné un dépôt dont l'API "customer-accounts" a déjà des exemples écrits à la main
    Quand Microcks juge le dépôt
    Alors le jugement de "customer-accounts" est réussi

  @microcks
  Scénario: un exemple dont la réponse contredit le contrat est rejeté
    Étant donné un dépôt dont l'API "customer-accounts" a un exemple dont la réponse contredit le contrat
    Quand Microcks juge le dépôt
    Alors le jugement de "customer-accounts" est en échec
    Et le jugement nomme l'opération "GET /customers/by-siren/{siren}"
