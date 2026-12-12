# language: fr
Fonctionnalité: Le workflow IA démarre après le niveau 1 quand il peut tourner
  Pour que les exemples déterministes soient tout de suite améliorés, le niveau 1 réussi lance le workflow IA
  du dépôt. Sur github.com, l'IA a besoin du secret COPILOT_GITHUB_TOKEN : sans lui, rien ne démarre et le
  niveau 1 dit quoi ajouter, au lieu d'un run IA en échec. Sur GHE.com, le job appelle Copilot avec sa propre
  permission : pas de secret.

  Scénario: avec le secret Copilot, le niveau 1 lance le workflow IA sur la branche par défaut
    Étant donné un dépôt dont le workflow IA est "improve-examples.lock.yml"
    Et le secret COPILOT_GITHUB_TOKEN est présent
    Quand le niveau 1 a fini sans erreur
    Alors le workflow "improve-examples.lock.yml" est lancé sur "main"

  Scénario: sans le secret Copilot sur github.com, rien ne démarre et le message dit quoi ajouter
    Étant donné un dépôt dont le workflow IA est "improve-examples.lock.yml"
    Quand le niveau 1 a fini sans erreur
    Alors aucun workflow n'est lancé
    Et le message cite "COPILOT_GITHUB_TOKEN"

  Scénario: sur GHE.com, la permission Copilot du job suffit, sans secret
    Étant donné un dépôt dont le workflow IA est "improve-examples.lock.yml"
    Et le workflow IA appelle Copilot avec la permission du job
    Quand le niveau 1 a fini sans erreur
    Alors le workflow "improve-examples.lock.yml" est lancé sur "main"

  Scénario: un dépôt sans workflow IA nommé garde le niveau 1 seul
    Étant donné un dépôt sans workflow IA
    Et le secret COPILOT_GITHUB_TOKEN est présent
    Quand le niveau 1 a fini sans erreur
    Alors aucun workflow n'est lancé
