# language: fr
Fonctionnalité: L'IA améliore la pull request du niveau 1 sur laquelle une personne pose le label « ai-examples »
  Une personne décide quand l'IA passe : elle pose le label « ai-examples » sur la pull request d'une API. L'IA
  améliore alors les exemples de cette API sur la branche de cette même pull request, au lieu d'en ouvrir une autre,
  et écrit sa propre section dans la description. Le label est retiré au lancement, pour pouvoir le reposer.

  Scénario: posé sur une pull request du niveau 1, le label ne donne à l'IA que cette pull request
    Étant donné les pull requests ouvertes "level-1/pastry" pour l'API "pastry" et "level-1/customer-accounts" pour l'API "customer-accounts", toutes deux du niveau 1
    Quand l'IA liste les pull requests à améliorer, déclenchée par le label sur celle de "level-1/pastry"
    Alors elle n'a que la pull request de "level-1/pastry", pour l'API "pastry"

  Scénario: lancée à la main, l'IA reprend toutes les pull requests ouvertes, celles du niveau 1 comprises
    Étant donné les pull requests ouvertes "level-1/pastry" pour l'API "pastry" et "level-1/customer-accounts" pour l'API "customer-accounts", toutes deux du niveau 1
    Quand l'IA liste les pull requests à améliorer, lancée à la main
    Alors elle a les pull requests de "level-1/pastry" et "level-1/customer-accounts"

  Scénario: une pull request d'un fork n'est jamais donnée à l'IA
    Étant donné une pull request ouverte "level-1/pastry" pour l'API "pastry", venue d'un fork
    Quand l'IA liste les pull requests à améliorer, déclenchée par le label sur celle de "level-1/pastry"
    Alors elle n'a aucune pull request

  Scénario: une relance du niveau 1 réécrit sa description mais garde la section écrite par l'IA
    Étant donné la pull request ouverte "level-1/pastry" dont la description contient une section de l'IA
    Quand le niveau 1 réécrit la description de "level-1/pastry"
    Alors la nouvelle description est celle du niveau 1, suivie de la section de l'IA inchangée

  Scénario: l'agent compilé se lance sur le label « ai-examples » et améliore la pull request ouverte
    Étant donné le workflow github.com fourni en exemple
    Quand il est compilé
    Alors la compilation réussit
    Et il se lance quand le label "ai-examples" est posé sur une pull request, et retire ce label
    Et il n'ajoute ses commits qu'aux pull requests titrées "[examples] " et étiquetées "examples"
    Et il réécrit seulement sa propre section de la description
    Et il étiquette "ai-generated" les pull requests qu'il change
