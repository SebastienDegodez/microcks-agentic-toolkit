---
name: improve-api-examples
description: Improves the Microcks examples of the OpenAPI contracts of a repository locally, as the level 2 agent does in CI - runs level 1, has a subagent improve each API's examples file with the toolkit's shared rules, then checks lint then Microcks and loops on failures. Use it whenever someone wants better, more coherent or more complete mock examples for contracts under apis/, wants to run level 2 locally, or wants to fill what a level 1 pull request left to complete, even if they don't name the skill.
---

# Improve the API examples, locally

The level 2 of the toolkit, run on a laptop. Everything that is specific (file names, rules, checks) comes from the
toolkit, never from this skill: the skill only orders the steps.

```
toolkit ─► level 1 ─► subagent applies the toolkit's rules ─► lint ─► Microcks ─► report
                            ▲                                  │        │
                            └────────── failures (3 rounds max) ◄┴────────┘
```

## 1. Get the toolkit

Run `bash <this skill>/scripts/toolkit.sh` from the root of the contracts repository. It prints the toolkit's path, at
the commit the repository's workflows pin, so that the laptop runs what the CI runs. Call it `$TK`. Read
`$TK/AGENTS.md` for the toolkit's file conventions before going further.

## 2. Run level 1

Level 1 needs the `foundry` command line: `FOUNDRY_BIN`, or `foundry` on the PATH, or built once with
`$TK/scripts/build-foundry.sh` at the commit `$TK/.github/actions/level-1/action.yml` pins (input `foundry-ref`).

Then `bash $TK/scripts/level1.sh . .level-1`, and for each API to improve,
`python3 $TK/scripts/merge-examples.py .level-1/<api>/examples.yaml apis/<api>` to bring in what level 1 proposes
without changing what is already there.

Choose the APIs the person named; otherwise the ones the level 1 manifest (`.level-1/manifest.json`) shows the most
gaps for. A contract level 1 cannot read is left out and reported.

## 3. One subagent per API

Hand each API to a subagent when the tool has them, otherwise do it yourself, one API at a time. Give it only:

- the rules: `$TK/prompts/improve-examples-rules.md`, the file the CI agent follows;
- what level 1 wrote for that API in `.level-1/` (manifest entry, proposal, report);
- the API's folder under `apis/`;
- on a later round, the failures of step 4, verbatim.

It changes only the files the rules allow and returns the paths it wrote and one line per example added or changed
(operation, name, status, why). Add nothing about the domain of the contracts: the rules and the contract are enough.

## 4. Check

`bash $TK/scripts/checks.sh . .checks/<api> <api>`: the lint first, then Microcks (Docker needed) only when the lint
passes. Lint warnings never block. On failure, send the reports under `.checks/<api>/` back to the subagent and check
again; stop after three rounds, since a value the contract cannot support is a question for the person. Without
Docker, run `$TK/scripts/lint.sh` alone and say that Microcks did not judge the files.

## 5. Report

Per API, in the person's language: the files changed, the subagent's table, the result of each check, what is left.
Point to `git diff`. Commit, push or open a pull request only if the person asks; the pull request then follows the
conventions the CI agent's pull requests follow (see `$TK/AGENTS.md`). Remove `.level-1/` and `.checks/` unless they
want to keep them.
