# Brancher la boîte à outils dans un dépôt de contrats

Un dépôt de contrats range une API par dossier : `apis/<api>/openapi.yaml`, et à côté ses fichiers APIExamples et
APIMetadata. Le fichier d'exemples que les niveaux 1 et 2 écrivent est `apis/<api>/<api>.examples.yaml`, nommé
d'après le dossier : un seul par API, partagé avec les personnes. Le niveau 1 n'y ajoute que les exemples qu'aucun
fichier d'exemples de l'API ne nomme encore et ne réécrit jamais un exemple déjà là ; l'agent l'améliore sur place.
Les autres fichiers APIExamples (un `examples.yaml` écrit à la main, un ancien `foundry.examples.yaml` ou
`ai.examples.yaml`) restent lus par les contrôles et par Microcks, mais plus aucun niveau ne les écrit. Quand un dispatcher ouvre un cas (un identifiant inconnu qui renvoie la 404
déclarée, des exemples qui ne diffèrent que par le corps), l'agent l'écrit dans `apis/<api>/<api>.metadata.yaml`,
nommé comme le fichier d'exemples : y mettre aussi les dispatchers écrits à la main. Un seul fichier par opération :
Microcks garde le dernier importé, le lint refuse donc deux fichiers qui fixent le même dispatcher.

Les erreurs des exemples suivent le schéma d'erreur du contrat ; sans schéma propre, l'agent écrit un Problem Details
(RFC 9457 : `type`, `title`, `status`, `detail`, `instance`).

Un fichier `.foundry/config.yaml` donne la graine du niveau 1 (`seed: "<nom du dépôt>"`) : même contrat
et même graine donnent les mêmes propositions.

Chaque section ci-dessous est indépendante : on peut ne brancher que les contrôles des PR.
[microcks-agentic-workflow](https://github.com/SebastienDegodez/microcks-agentic-workflow) est un dépôt de contrats
de démonstration branché de cette façon sur github.com.

## Dans quel ordre

```
① Exemples déterministes          à la main, à chaque push sur apis/ ou .foundry/, ou chaque semaine
   (deterministic-examples.yml, « Deterministic examples »)
   foundry generate → ajout à <api>.examples.yaml → lint → Microcks → une PR « [examples] » par API
        │
        │  une personne pose le label « ai-examples » sur la PR d'une API
        ▼
③ Exemples IA                     (ai-examples.md, « AI examples »), le label est retiré au lancement
   l'agent merge main dans la branche de CETTE PR, améliore <api>.examples.yaml → lint → Microcks
   → pousse sur la même PR, écrit sa section de description, ajoute le label ai-generated
        │
② Contrôles (checks.yml)          automatiques sur chaque PR : lint → Microcks
```

Lancé à la main sans numéro de PR, l'agent reprend toutes les PR ouvertes et ouvre une PR pour une API qui n'en a pas.
Une relance du niveau 1 réécrit sa partie de la description et garde la section de l'IA.

Une relance n'ouvre jamais une deuxième PR pour la même API : elle met à jour celle qui est encore ouverte.

```
PR ouverte pour l'API ?
  non → nouvelle branche depuis main → nouvelle PR
  oui → branche de la PR + merge de main (jamais de rebase ni de force push)
        → ajoute seulement ce qui manque, garde ce qu'une personne y a corrigé
        → pousse seulement si le fichier d'exemples change
        → met à jour la description (et, au niveau 1, le label needs-values selon Microcks)
```

Le niveau 2 pousse sur la même PR (`push-to-pull-request-branch`, `update-pull-request` en `replace-island` et
`add-labels` de gh-aw). Une branche en conflit avec main n'est pas touchée : le run le signale, à résoudre à la main.

Le résumé du niveau 1 et chacune de ses PR disent quel commit d'API Foundry a tourné et quelles techniques
(par défaut toutes : nominal, erreurs déclarées, valeurs limites, partitions d'équivalence).

## GitHub (github.com)

**1. Contrôles des PR.** Copier [checks.yml](../examples/consumer/github.com/checks.yml) dans `.github/workflows/`.
Chaque PR qui touche `apis/` ou `.foundry/` passe le lint puis Microcks. Pour bloquer la fusion sur un échec, rendre le
contrôle « Lint, then Microcks » obligatoire dans la règle de protection de la branche principale.

**2. Niveau 1.** Copier [deterministic-examples.yml](../examples/consumer/github.com/deterministic-examples.yml) dans `.github/workflows/`. À chaque
push sur la branche principale, à la main ou chaque lundi, il ouvre une PR brouillon par API dont la proposition
apporte au moins un exemple nouveau. À régler une fois :

- *Settings › Actions › General › Allow GitHub Actions to create and approve pull requests* : à cocher, sinon la
  branche est poussée mais la PR est refusée (le run le dit).
- Les labels `examples` et `needs-values` sont créés au premier usage.

**3. Niveau 2.** Copier [ai-examples.md](../examples/consumer/github.com/ai-examples.md) dans
`.github/workflows/`, ainsi que [.github/aw/actions-lock.json](../.github/aw/actions-lock.json) (il épingle par SHA
les actions de gh-aw), lancer `gh aw compile` (extension [gh-aw](https://github.github.com/gh-aw/)) et committer les
fichiers. À régler une fois :

- le secret `COPILOT_GITHUB_TOKEN` : un jeton d'un compte qui a Copilot (sur github.com seulement : sur GHE.com, la permission
  `copilot-requests` du job le remplace, voir plus bas) ;
- le même réglage *Allow GitHub Actions to create and approve pull requests* ;
- le label `ai-examples` : c'est lui qu'on pose sur une PR pour lancer l'IA dessus (le créer une fois, par exemple
  `gh label create ai-examples`).

L'agent ne peut changer que `apis/<api>/<api>.examples.yaml` : une branche qui touche un contrat, un fichier
APIMetadata ou un autre fichier d'exemples est refusée avant le lint, et aucune PR n'est ouverte. Comme ce fichier
n'est plus réservé à l'IA, il ne porte plus la mention `# Generated by AI, review needed.` en première ligne (le
contrôle « AI file flagged » d'API Foundry ne vise que les fichiers `*.ai-examples.yaml`) : c'est la PR de l'agent
qui le dit, par le label `ai-generated` (créé au premier usage) et la première ligne de sa description.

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
   [deterministic-examples.yml](../examples/consumer/azure-devops/deterministic-examples.yml) dans le dépôt de contrats, corriger le nom du projet et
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
