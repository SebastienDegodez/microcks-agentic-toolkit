---
name: improve-api-examples
description: Improves the Microcks APIExamples of a contracts repository locally, as the level 2 agent does in CI - runs level 1 (API Foundry), has a subagent improve apis/<api>/<api>.examples.yaml in place with the shared rules, then checks lint then Microcks and loops on failures. Use it whenever someone wants better, more coherent or more complete mock examples for OpenAPI contracts under apis/, wants to "run level 2 locally", fill the needs-values gaps of a level 1 pull request, or try the agent before pushing, even if they don't name the skill.
---

# Improve the API examples, locally

The same level 2 as the GitHub Agentic Workflow of microcks-agentic-toolkit, on a laptop: one improvement per API, made in
place in `apis/<api>/<api>.examples.yaml` (the API's one examples file, shared with level 1 and with people), accepted
only once the lint and Microcks pass. Nothing is committed or pushed unless the
person asks: they review the files first, as they would review the pull request.

```
toolkit ─► level 1 (manifest) ─► subagent improves <api>.examples.yaml ─► Lint ─► Microcks ─► report
                                       ▲                                      │         │
                                       └──────────── failures (≤ 3 rounds) ◄──┴─────────┘
```

## 1. Find the toolkit

Run `bash <this skill>/scripts/toolkit.sh` from the root of the contracts repository. It prints the toolkit's path:
the repository itself when it is the toolkit, otherwise a copy of microcks-agentic-toolkit in `.github/.toolkit/`
that git ignores, at the commit the repository's workflows pin (`toolkit-ref:`), so that the laptop runs what the CI
runs. `TOOLKIT_URL` and `TOOLKIT_REF` choose another source or commit (a GHE.com or Azure Repos mirror, a repository
with no workflow). Call it `$TK` below.

## 2. Level 1, the starting point

Level 1 needs the `foundry` command line. Use `FOUNDRY_BIN` or `foundry` on the PATH when there is one; otherwise build
it once, at the commit the CI pins (`foundry-ref` in `$TK/.github/actions/level-1/action.yml`); it needs the .NET SDK
that `global.json` of the sources names, and a few minutes:

```bash
ref=$(python3 -c 'import sys, yaml; print(yaml.safe_load(open(sys.argv[1]))["inputs"]["foundry-ref"]["default"])' \
  $TK/.github/actions/level-1/action.yml)
bash $TK/scripts/build-foundry.sh fetch "$ref" ~/.cache/api-foundry/src
bash $TK/scripts/build-foundry.sh build ~/.cache/api-foundry/src ~/.cache/api-foundry/cli
export FOUNDRY_BIN=~/.cache/api-foundry/cli/foundry
```

Then `bash $TK/scripts/level1.sh . .level-1`. It writes `.level-1/manifest.json` (per API: operations, declared
responses, existing and proposed examples, and the gaps `no-example`, `no-error-response`, `placeholder-values`) and
`.level-1/<api>/examples.yaml`, the deterministic proposal. A contract level 1 cannot read is reported; leave that API
out and say so.

Choose the APIs: the ones the person named, otherwise those with the most gaps first, at most five. One API per
subagent keeps each context small and each result reviewable on its own.

For each chosen API, bring in the level 1 examples no examples file holds yet (the `new` of the manifest), exactly as
the CI does:

```bash
python3 $TK/scripts/merge-examples.py .level-1/<api>/examples.yaml apis/<api>
```

It adds them to `apis/<api>/<api>.examples.yaml`, creating the file when needed, and changes no example already there.

## 3. The subagent writes the examples

Hand each API to a subagent when your tool has them (Claude Code: the Agent tool; Copilot CLI: a task agent), so that the
long reading of contracts stays out of the main conversation; otherwise do it yourself, one API at a time. Give it:

- the rules to follow: `$TK/prompts/improve-examples-rules.md`, the same file the CI agent reads, so that both improve
  examples the same way;
- the API's entry of `.level-1/manifest.json`, `.level-1/<api>/examples.yaml` and its `report.txt`;
- the contract `apis/<api>/openapi.yaml` and the examples files beside it: it changes only
  `apis/<api>/<api>.examples.yaml` (and `apis/<api>/<api>.metadata.yaml` when the rules call for a dispatcher), never
  the contract, another APIMetadata file or another examples file;
- on a later round, the failures of step 4, verbatim;
- what to return: the path it wrote and one line per example added or changed (operation, name, status, why).

## 4. Lint, then Microcks

```bash
bash $TK/scripts/checks.sh . .checks/<api> <api>
```

The lint runs first (Spectral with the Microcks ruleset on the contract, the Microcks schemas on every examples file);
Microcks runs only when the lint passes, started with Docker. Lint warnings never block: they are Microcks conventions
the contract does not follow, often because its examples live in separate files. When the checks fail, send the
reports (`.checks/<api>/lint/lint.md`, `.checks/<api>/judgement/judgement.md`) back to the subagent and check again. Stop
after three rounds: a value the contract cannot support is a question for the person, not something to force.

Docker is required for Microcks. Without it, run the lint alone (`bash $TK/scripts/lint.sh . .checks/<api>/lint <api>`)
and say plainly that Microcks did not judge the files.

## 5. Report

For each API, in the person's language: the file changed, the table the subagent returned, the result of each check,
and what is left (a gap not closed, a question). Point to `git diff`; offer to commit on a branch `examples/<api>` and
open the pull request, and do it only if they say so: its description starts with `Generated by AI, review needed.`
and carries the labels `examples` and `ai-generated`, as the CI agent's do. Remove `.level-1/` and `.checks/` unless they want to keep them.
