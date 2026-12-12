# language: fr
Fonctionnalité: Le niveau 1 ouvre ses pull requests sur GitHub ou sur Azure Repos, et les met à jour à chaque relance
  Le même niveau 1 tourne sur GitHub Actions et sur Azure Pipelines : seule la forge qui reçoit
  la pull request change. Une relance ne rouvre jamais une pull request déjà ouverte pour la même API :
  elle la met à jour, par-dessus ce qu'une personne y a déjà poussé.

  Scénario: une proposition contrôlée devient une pull request brouillon sur Azure Repos
    Étant donné un dépôt git dont l'API "claims-and-contracts" n'a qu'un contrat
    Et le niveau 1 a préparé et contrôlé ses branches, Microcks rejetant "claims-and-contracts"
    Quand le niveau 1 ouvre ses pull requests sur Azure Repos
    Alors Azure Repos reçoit une pull request brouillon de "level-1/claims-and-contracts" vers "main"
    Et elle porte les labels "examples" et "needs-values"

  Scénario: une relance met à jour la pull request ouverte sans effacer ce qu'une personne y a corrigé
    Étant donné un dépôt git dont l'API "claims-and-contracts" n'a qu'un contrat
    Et le niveau 1 a ouvert sa pull request sur Azure Repos, Microcks rejetant "claims-and-contracts"
    Et une personne a remplacé "customerId-1" par "C-1001" sur la branche "level-1/claims-and-contracts"
    Et une personne a ajouté au contrat sur main l'opération "GET /customers/{customerId}/summary"
    Quand le niveau 1 est relancé sur Azure Repos, Microcks acceptant "claims-and-contracts"
    Alors Azure Repos ne reçoit aucune nouvelle pull request
    Et la branche "level-1/claims-and-contracts" garde la correction de la personne
    Et la branche "level-1/claims-and-contracts" contient l'exemple "nominal" de "GET /customers/{customerId}/summary"
    Et la description de la pull request est mise à jour
    Et la pull request ne porte plus le label "needs-values"

  Scénario: une relance sans rien de neuf ne pousse rien mais remet à jour la pull request ouverte
    Étant donné un dépôt git dont l'API "claims-and-contracts" n'a qu'un contrat
    Et le niveau 1 a ouvert sa pull request sur Azure Repos, Microcks rejetant "claims-and-contracts"
    Et une personne a remplacé "customerId-1" par "C-1001" sur la branche "level-1/claims-and-contracts"
    Quand le niveau 1 est relancé sur Azure Repos, Microcks acceptant "claims-and-contracts"
    Alors Azure Repos ne reçoit aucune nouvelle pull request
    Et la branche "level-1/claims-and-contracts" n'a pas bougé
    Et la pull request ne porte plus le label "needs-values"

  Scénario: une relance depuis un clone superficiel, comme en CI, met quand même à jour la pull request ouverte
    Étant donné un dépôt git dont l'API "claims-and-contracts" n'a qu'un contrat
    Et le niveau 1 a ouvert sa pull request sur Azure Repos, Microcks rejetant "claims-and-contracts"
    Et une personne a remplacé "customerId-1" par "C-1001" sur la branche "level-1/claims-and-contracts"
    Et une personne a ajouté au contrat sur main l'opération "GET /customers/{customerId}/summary"
    Quand le niveau 1 est relancé sur Azure Repos depuis un clone superficiel de main, Microcks acceptant "claims-and-contracts"
    Alors Azure Repos ne reçoit aucune nouvelle pull request
    Et la branche "level-1/claims-and-contracts" garde la correction de la personne
    Et la branche "level-1/claims-and-contracts" contient l'exemple "nominal" de "GET /customers/{customerId}/summary"
