# language: fr
Fonctionnalité: Le niveau 1 ouvre ses pull requests sur GitHub ou sur Azure Repos
  Le même niveau 1 tourne sur GitHub Actions et sur Azure Pipelines : seule la forge qui reçoit
  la pull request change.

  Scénario: une proposition contrôlée devient une pull request brouillon sur Azure Repos
    Étant donné un dépôt git dont l'API "claims-and-contracts" n'a qu'un contrat
    Et le niveau 1 a préparé et contrôlé ses branches, Microcks rejetant "claims-and-contracts"
    Quand le niveau 1 ouvre ses pull requests sur Azure Repos
    Alors Azure Repos reçoit une pull request brouillon de "level-1/claims-and-contracts" vers "main"
    Et elle porte les labels "examples" et "needs-values"
