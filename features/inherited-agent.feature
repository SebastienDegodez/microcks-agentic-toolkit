# language: fr
Fonctionnalité: L'agent du niveau 2 est hérité d'un seul fichier commun, sur github.com et sur GHE.com
  Pour qu'une organisation définisse l'agent une fois et que chaque dépôt l'hérite,
  le workflow d'un dépôt importe le fichier commun ; seuls le moteur Copilot et l'adresse de la copie
  de la boîte à outils (recopiée sur GHE.com) disent l'hôte.

  Scénario: un dépôt github.com hérite de l'agent commun
    Étant donné le workflow d'un dépôt qui importe l'agent commun avec le moteur Copilot par défaut
    Quand le workflow est compilé
    Alors la compilation réussit
    Et le workflow compilé ouvre au plus 5 pull requests en brouillon, étiquetées "examples" et "ai-generated"
    Et le workflow compilé n'autorise de changement qu'aux fichiers "apis/*/*.examples.yaml" et "apis/*/*.metadata.yaml"
    Et le workflow compilé ne vise aucun hôte "ghe.com"
    Et le workflow compilé n'ajoute ses commits et sa description qu'à au plus 5 de ses pull requests ouvertes, titrées "[examples] " et étiquetées "examples" et "ai-generated"

  Scénario: un dépôt GHE.com hérite du même agent en changeant seulement le point d'entrée Copilot
    Étant donné le workflow d'un dépôt qui importe l'agent commun avec le point d'entrée Copilot "copilot-api.acme.ghe.com"
    Quand le workflow est compilé pour l'hôte "acme.ghe.com"
    Alors la compilation réussit
    Et le workflow compilé envoie l'inférence à "copilot-api.acme.ghe.com"
    Et le workflow compilé autorise le domaine "copilot-api.acme.ghe.com"
    Et le workflow compilé ouvre au plus 5 pull requests en brouillon, étiquetées "examples" et "ai-generated"

  Scénario: les deux workflows ne diffèrent que par le moteur, la copie de la boîte à outils et les requêtes Copilot du job
    Étant donné le workflow github.com et le workflow GHE.com fournis en exemple
    Alors ils ne diffèrent que par les blocs "engine", "imports" et "permissions"
    Et le workflow GHE.com donne au job la permission "copilot-requests: write"
