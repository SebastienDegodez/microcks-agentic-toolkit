# Agents guide

What this repository is and how it is laid out is in [README.md](README.md). This page holds what an agent needs to
change it safely.

This is the toolkit only: it holds no API of its own. Contracts repositories call it, pinned to a full commit SHA; the
demo one is SebastienDegodez/microcks-agentic-workflow. A change here reaches them only when they move their pin.

## Layout

| Path | Holds | Rule |
| --- | --- | --- |
| `apis/<api>/openapi.yaml` (in a contracts repository) | The contract | Never changed by the level 2 agent. |
| `apis/<api>/<api>.examples.yaml` (in a contracts repository) | The API's one examples file (APIExamples), named after its folder, shared by level 1, the agent and people | Level 1 only adds the examples no examples file of the API names yet (`merge-examples.py`, a text merge: the lines already there stay as they are); the agent improves it in place, following the rules. No first-line marker: the agent's pull request carries the label `ai-generated`. |
| `apis/<api>/<api>.metadata.yaml` (in a contracts repository) | The APIMetadata the agent may write, only for a dispatcher (FALLBACK, JSON_BODY, QUERY_HEADER, or JS when the case combines several criteria or needs a computation) | Named like the examples file so that one finds both; it may also hold the dispatchers a person set. The judge accepts this name and `<api>.examples.yaml`, nothing else. One operation's dispatcher in one file only: Microcks keeps the one imported last, so the lint refuses two. |
| `apis/<api>/*.yaml` (in a contracts repository) | Other APIExamples (a person's `examples.yaml`, an older `foundry.examples.yaml` or `ai.examples.yaml`) and APIMetadata | Still linted, imported into Microcks and counted by the manifest; never written by level 1 nor the agent (`judge-agent-output.sh` refuses a branch that changes anything but `apis/<api>/<api>.examples.yaml` and `apis/<api>/<api>.metadata.yaml`). |
| `.foundry/config.yaml` (in a contracts repository) | Seed of level 1 | Same contract + same seed = same proposals. |
| `scripts/` | Level 1 (`build-foundry.sh`, `level1.sh`, `manifest.py`, `merge-examples.py`, `level1-branches.sh`), the checks in order (`checks.sh` = `lint.sh` + `lint.py`, then `microcks-check.sh`; `check-branches.sh` per level 1 branch; `start-microcks.sh`), the pull requests (`open-level1-prs.sh` + `forge/<forge>.sh`), all of level 1 (`propose.sh`), the agent's gate (`judge-agent-output.sh`), the pull requests the agent improves (`open-pull-requests.sh`) | The only logic: every CI and the local skill call these, never their own copy. Bash + Python 3 with PyYAML and jsonschema; Spectral and the Microcks ruleset pinned in `scripts/lint/package.json`. They speak to the CI through `lib/ci.sh` (GitHub, Azure Pipelines or a terminal). |
| `schemas/` | Microcks APIExamples and APIMetadata v1alpha1 schemas | Copied from Microcks; `lint.py` drops their `#…` `$id` values before validating. |
| `prompts/improve-examples-rules.md` | The rules of the level 2 agent | Shared by the gh-aw agent and the local skill: platform-neutral, no CI path, no tool name. |
| `.github/actions/`, `.github/workflows/checks.yml`, `deterministic-examples.yml` | GitHub wrappers: composite actions and reusable workflows (`workflow_call` only) | Thin: set up the runner, call `scripts/`. A caller gives `toolkit-ref` (the SHA its `uses:` pins), `toolkit-repository` on GHE.com (its mirror), and the secret `toolkit-token` while the toolkit is private: the job token of a contracts repository cannot read another private repository. |
| `azure-pipelines/` | Azure Pipelines job templates, extended by a contracts repository | Thin, like the GitHub wrappers; checkouts land in `$(Agent.BuildDirectory)/contracts` and `/toolkit`. Validate against the Azure Pipelines schema (`service-schema.json` of microsoft/azure-pipelines-vscode): it wants booleans quoted. |
| `.github/workflows/shared/microcks-agent.md` | The one agent every repository inherits (`imports: - uses: SebastienDegodez/microcks-agentic-toolkit/.github/workflows/shared/microcks-agent.md@<sha>`) | Must name no host. The engine stays in the importing workflow. Its steps fetch the toolkit at the import input `toolkit-ref` (with the secret `TOOLKIT_TOKEN` when set) and copy it to `.github/.toolkit/`, where the agent reads the rules. |
| `.github/workflows/acceptance.yml` | This repository's CI: pinned-actions check, then the scenarios | The only workflow that runs on this repository. |
| `.agents/skills/improve-api-examples/` | Level 2 on a laptop (Copilot CLI reads `.agents/skills`, Claude Code `.claude/skills`, a symlink) | Generic: it only orders the steps, everything specific comes from the toolkit (rules, scripts, this file). Same rules file, same checks; commits nothing unless asked. Copied into a contracts repository, `scripts/toolkit.sh` fetches the toolkit at the `toolkit-ref` its workflows pin. Its evals run in a contracts repository. |
| `examples/consumer/` | What a contracts repository copies, per host | github.com and GHE.com differ only by the `engine` and `imports` blocks (an acceptance scenario checks it). |
| `docs/brancher.md` | The setup guide for people | French; settings and secrets live there, not in the README. |
| `features/` | Acceptance scenarios (Cucumber, French) | Written before the code. They start from `features/fixtures/` (three contracts and a `.foundry/` seed, copied from the demo contracts repository), never from a contracts repository. |

## Working rules

- Acceptance first: add or change a scenario in `features/`, see it fail, then change the code.
- Every `uses:` names a full commit SHA, with the tag in a comment (`@<sha> # v7.0.1`): actions, reusable workflows,
  gh-aw imports, the examples to copy. `scripts/check-pinned-actions.sh` fails CI otherwise. The examples cannot pin
  the commit that holds them: they pin an earlier commit of this repository, bumped when it matters. Find a SHA with
  `git ls-remote --tags https://github.com/<owner>/<repo>` (an annotated tag: take its `^{}` line).
- The shared agent is compiled only by the repositories that import it (`gh aw compile` there, after moving their pin);
  the acceptance scenarios compile the examples of `examples/consumer/` against it. gh-aw pins its own actions from
  `.github/aw/actions-lock.json`, which contracts repositories copy; add an entry there when gh-aw moves to a new
  version.
- gh-aw pitfalls met so far:
  - a shared file cannot set `engine`; the importing workflow always gives it;
  - `services:` with published ports need the `docker-sudo-iptables` sandbox, so Microcks is started by a trusted
    step instead, outside the agent's sandbox;
  - the safe-outputs job runs even when the agent job fails, so the Microcks gate lives in
    `safe-outputs.threat-detection.post-steps`: a failing detection job stops the pull requests.
  - a secret named in the shared file (`TOOLKIT_TOKEN`) is a "new restricted secret" for gh-aw's safe update mode: the
    first compile in a contracts repository warns, `gh aw compile --approve` records it.
- Microcks pitfalls: a mock path writes spaces as `+`; a test run on a Microcks that just started can play no
  request, so the judge runs it again while the repository holds examples; a re-import keeps examples of the previous
  import, so the judge deletes the service first and judges one API per branch.
- One pull request per API and per level, updated on each re-run, never replaced: level 1 builds on the branch of the
  pull request still open (`level1-branches.sh`: merge of the base, never a rebase nor a force push, then only the
  missing examples), pushes only when the examples file changes, and always refreshes the description and the label
  `needs-values` from this run's checks. The agent does the same through `push-to-pull-request-branch` and
  `update-pull-request`, on its pull requests only (title prefix and labels); the judge fetches `origin` so that it can
  judge a bundle built on such a branch.
- Checks run before a pull request exists, in order: lint, then Microcks only if the lint passes. A level 1 branch
  that fails the lint gets no pull request; one Microcks rejects gets `needs-values`. The agent's branches get no
  pull request on either failure.
- `scripts/lint/spectral.yaml` extends the Microcks ruleset first: it turns `spectral:oas` off, so `spectral:oas` comes
  after it. Errors fail the lint; warnings (missing Microcks conventions, such as inline examples) are only reported.
  `oas3-valid-media-example` is off: the Pastry contract gives XML examples as strings.
- Microcks picks a mock among responses with the same dispatch criteria at random, then narrows by Accept: API
  Foundry writes `Accept` on the examples of an operation with several media types, otherwise a JSON example can be
  served as XML about one run in two (the Pastry fixture shows it).
- An example name used by two APIExamples files of one API makes them compete for the same mock: level 1 never adds a
  name another examples file of the API already holds, and the agent improves only what `<api>.examples.yaml` holds.
- API Foundry's `ai-file-flagged` check concerns only files named `*.ai-examples.yaml`: `<api>.examples.yaml` is not
  one, so it needs no `# Generated by AI, review needed.` first line. The agent's pull request says it instead (label
  `ai-generated`, first line of its description).
- Errors in examples follow the contract's error schema; without one (no schema, a free-form object,
  `application/problem+json`), the agent writes RFC 9457 Problem Details (`type`, `title`, `status`, `detail`,
  `instance`). A 404 example answers only the identifier it names unless a `FALLBACK` dispatcher points to it.
- Level 1 fills a required boolean, an error `code` and an identifier from the contract alone and notes them "to
  review"; it leaves any other required value out, noted "to complete" (an API Foundry rule). A proposal Microcks
  still rejects gets the label `needs-values` instead of being dropped.
