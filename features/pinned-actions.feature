# language: fr
Fonctionnalité: Toute action et tout workflow réutilisé sont épinglés à un commit complet
  Pour qu'un dépôt qui exige des actions épinglées accepte nos workflows, et qu'une étiquette
  déplacée ne change pas ce qui tourne, chaque `uses:` vise un SHA de 40 caractères.

  Scénario: les workflows, les actions, les fichiers compilés et les exemples à copier sont épinglés
    Quand on cherche les références non épinglées du dépôt
    Alors il n'y en a aucune

  Scénario: une action citée par étiquette est signalée avec son fichier
    Étant donné un workflow qui utilise "actions/checkout@v4"
    Quand on cherche les références non épinglées de ce workflow
    Alors la référence "actions/checkout@v4" est signalée
