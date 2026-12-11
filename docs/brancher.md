# Brancher la boîte à outils dans un dépôt de contrats

Un dépôt de contrats range une API par dossier : `apis/<api>/openapi.yaml`, et à côté ses fichiers APIExamples et
APIMetadata. Un fichier `.foundry/config.yaml` donne la graine du niveau 1 (`seed: "<nom du dépôt>"`) : même contrat
et même graine donnent les mêmes propositions.

Chaque section ci-dessous est indépendante : on peut ne brancher que les contrôles des PR.
[microcks-agentic-workflow](https://github.com/SebastienDegodez/microcks-agentic-workflow) est un dépôt de contrats
de démonstration branché de cette façon sur github.com.

## Dans quel ordre

```
① Niveau 1 (level-1.yml)          à la main, à chaque push sur apis/ ou .foundry/, ou chaque semaine
   foundry generate → lint → Microcks → une PR « level 1 » par API
        │
② Contrôles (checks.yml)          automatiques sur chaque PR : lint → Microcks
        │   on merge les PR du niveau 1
        ▼
③ Niveau 2 (improve-examples)     à la main, ou chaque semaine après le niveau 1
   l'agent relance le niveau 1, écrit ai.examples.yaml → lint → Microcks → une PR
        │
② Contrôles à nouveau sur sa PR
```

Le résumé du niveau 1 et chacune de ses PR disent quel commit d'API Foundry a tourné et quelles techniques
(par défaut toutes : nominal, erreurs déclarées, valeurs limites, partitions d'équivalence).

## GitHub (github.com)

**1. Contrôles des PR.** Copier [checks.yml](../examples/consumer/github.com/checks.yml) dans `.github/workflows/`.
Chaque PR qui touche `apis/` ou `.foundry/` passe le lint puis Microcks. Pour bloquer la fusion sur un échec, rendre le
contrôle « Lint, then Microcks » obligatoire dans la règle de protection de la branche principale.

**2. Niveau 1.** Copier [level-1.yml](../examples/consumer/github.com/level-1.yml) dans `.github/workflows/`. À chaque
push sur la branche principale, à la main ou chaque lundi, il ouvre une PR brouillon par API dont la proposition
change le dépôt. À régler une fois :

- *Settings › Actions › General › Allow GitHub Actions to create and approve pull requests* : à cocher, sinon la
  branche est poussée mais la PR est refusée (le run le dit).
- Les labels `examples` et `needs-values` sont créés au premier usage.

**3. Niveau 2.** Copier [improve-examples.md](../examples/consumer/github.com/improve-examples.md) dans
`.github/workflows/`, ainsi que [.github/aw/actions-lock.json](../.github/aw/actions-lock.json) (il épingle par SHA
les actions de gh-aw), lancer `gh aw compile` (extension [gh-aw](https://github.github.com/gh-aw/)) et committer les
fichiers. À régler une fois :

- le secret `COPILOT_GITHUB_TOKEN` : un jeton d'un compte qui a Copilot ;
- le même réglage *Allow GitHub Actions to create and approve pull requests*.

**Tant que la boîte à outils est privée.** Deux réglages de plus, inutiles une fois le dépôt
`microcks-agentic-toolkit` public :

- dans la boîte à outils, *Settings › Actions › General › Access* : *Accessible from repositories owned by the user*
  (ou de l'organisation), sinon le dépôt de contrats ne peut pas appeler ses workflows réutilisables ;
- dans le dépôt de contrats, le secret `TOOLKIT_TOKEN` : un jeton à grain fin en lecture seule (*Contents: Read*) sur
  la boîte à outils. Les workflows et l'agent en ont besoin pour récupérer les scripts : le jeton du job ne lit que
  son propre dépôt. Sans ce secret, ils utilisent le jeton du job, ce qui suffit pour une boîte à outils publique.

**Épingler.** Toutes les références sont épinglées à un commit complet (SHA de 40 caractères), ce qu'exige une
politique « actions épinglées » : `uses: …@<sha>` et `toolkit-ref: <sha>` désignent la même version de la boîte à
outils. Pour en changer, remplacer le SHA partout (`uses:`, `toolkit-ref:`, et l'import de l'agent), puis relancer
`gh aw compile`. Depuis une copie de la boîte à outils, `bash scripts/check-pinned-actions.sh <dépôt>` liste ce qui
n'est pas épinglé ; la CI de la boîte à outils le refuse chez elle.

## GitHub Enterprise Cloud (GHE.com)

Un workflow de GHE.com ne peut pas appeler un workflow de github.com : on recopie la boîte à outils dans l'entreprise.

1. Recopier la boîte à outils dans l'entreprise (par exemple `acme/microcks-agentic-toolkit`), et rejouer la recopie
   à chaque version voulue : les commits gardent leur SHA.
2. Copier les fichiers de [examples/consumer/ghe.com/](../examples/consumer/ghe.com/) : ils nomment la copie
   (`toolkit-repository`) au lieu du dépôt d'origine.
3. Pour le niveau 2, `engine.api-target` donne le point d'entrée Copilot du tenant :
   `copilot-api.<tenant>.ghe.com`.
4. Toujours pour le niveau 2, `permissions: copilot-requests: write` fait payer les requêtes Copilot par le plan
   Copilot de l'entreprise, avec le jeton du job : pas de secret `COPILOT_GITHUB_TOKEN` (il serait ignoré). Il faut
   Copilot et la facturation centralisée activés ; sinon, retirer la ligne et créer le secret comme sur github.com.

Les autres réglages sont les mêmes que sur github.com. API Foundry (pour construire le niveau 1) et l'image
Microcks restent téléchargées depuis github.com et quay.io : les runners doivent pouvoir les joindre.

## Azure DevOps

Le niveau 2 n'existe pas sur Azure DevOps ; les contrôles et le niveau 1 oui, avec les mêmes scripts.

1. Recopier la boîte à outils dans Azure Repos (par exemple le dépôt `microcks-agentic-toolkit` du projet
   `Contracts`).
2. Copier [checks.yml](../examples/consumer/azure-devops/checks.yml) et
   [level-1.yml](../examples/consumer/azure-devops/level-1.yml) dans le dépôt de contrats, corriger le nom du projet et
   du dépôt de la copie (`resources.repositories`), puis créer un pipeline pour chacun.
3. **Contrôles des PR** : Azure Repos les lance par une stratégie de branche (*Branch policies › Build validation*)
   sur la branche principale, avec le pipeline `checks`.
4. **Niveau 1** : donner au compte de build du projet (*<projet> Build Service*) les droits
   *Contribute*, *Create branch* et *Contribute to pull requests* sur le dépôt de contrats.

Les agents hébergés Ubuntu conviennent : Docker, Python, Node.js et git y sont. Un agent privé doit les avoir, et
joindre github.com (API Foundry), quay.io (Microcks) et registry.npmjs.org (Spectral).

## En local : le niveau 2 dans Claude Code ou Copilot CLI

Le skill [improve-api-examples](../.agents/skills/improve-api-examples/SKILL.md) fait le niveau 2 sur un poste : il
lance le niveau 1, confie chaque API à un sous-agent qui suit les mêmes [règles](../prompts/improve-examples-rules.md)
que l'agent de la CI, puis passe le lint et Microcks, et recommence jusqu'à trois fois sur un échec. Il ne committe ni
ne pousse rien sans qu'on le demande.

1. Copier le dossier `.agents/skills/improve-api-examples/` dans le dépôt de contrats. Copilot CLI le lit dans
   `.agents/skills/` ; pour Claude Code, ajouter le lien `.claude/skills/improve-api-examples` vers ce dossier
   (`ln -s ../../.agents/skills/improve-api-examples .claude/skills/`).
2. Demander par exemple : « améliore les exemples de l'API claims-and-contracts ».

Il faut sur le poste : Docker (Microcks), Python 3 avec PyYAML et jsonschema, Node.js (Spectral), et le SDK .NET la
première fois (construction de la commande `foundry`). Le skill récupère la boîte à outils au commit que les workflows
du dépôt épinglent (`toolkit-ref:`), avec les identifiants git du poste. Sur GHE.com ou Azure DevOps, ou sans
workflow, `TOOLKIT_URL` et `TOOLKIT_REF` désignent la copie et le commit.

## Les contrôles seuls, en local

Depuis une copie de la boîte à outils :

```bash
bash scripts/checks.sh <dépôt de contrats> .checks
```

Le lint, puis Microcks lancé par Docker. Les rapports sont dans `.checks/lint/` et `.checks/judgement/`.
