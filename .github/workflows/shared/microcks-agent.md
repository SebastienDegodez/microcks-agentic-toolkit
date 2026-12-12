---
# The agent that improves the APIExamples of a contracts repository. One file, inherited by every repository on
# github.com and on GHE.com: it names no host. The importing workflow gives the trigger and the engine; on GHE.com the
# engine carries the tenant's Copilot endpoint (`api-target`), nothing else changes.
import-schema:
  toolkit-repository:
    type: string
    default: https://github.com/SebastienDegodez/microcks-agentic-toolkit
    description: The git URL of this toolkit; on GHE.com, its mirror in the enterprise.
  toolkit-ref:
    type: string
    default: main
    description: The commit of the toolkit whose level 1, checks and rules run; give the one the import pins.
  max-apis:
    type: integer
    minimum: 1
    maximum: 5
    default: 5
    description: How many APIs one run may improve, one pull request each.

permissions:
  contents: read
  pull-requests: read

# The whole history and the branches of level 1 and of the agent: the agent merges the base into the branch of the
# pull request it improves.
checkout:
  fetch-depth: 0
  fetch: ["examples/*", "level-1/*"]


steps:
  - name: Fetch the toolkit (level 1 and the checks)
    env:
      GH_TOKEN: ${{ secrets.TOOLKIT_TOKEN || github.token }}
      FETCH_TOOLKIT: &fetch-toolkit |
        # The toolkit on the workflow's own host may be private: TOOLKIT_TOKEN reads it, or the job token when the
        # repository can (a public toolkit). Another host is read anonymously.
        url=$1 ref=$2 into=$3
        git init -q "$into"
        auth=()
        case "$url" in "$GITHUB_SERVER_URL"/*)
          auth=(-c "http.extraheader=AUTHORIZATION: basic $(printf 'x-access-token:%s' "$GH_TOKEN" | base64 -w0)") ;;
        esac
        git -C "$into" "${auth[@]}" fetch -q --depth 1 "$url" "$ref"
        git -C "$into" checkout -q FETCH_HEAD
    run: |
      bash -c "$FETCH_TOOLKIT" -- "${{ github.aw.import-inputs.toolkit-repository }}" "${{ github.aw.import-inputs.toolkit-ref }}" "$RUNNER_TEMP/toolkit"
      # A local action must live in the workspace; git ignores the copy so that it never reaches a pull request.
      mkdir -p .github/.toolkit/.github
      cp -R "$RUNNER_TEMP/toolkit/.github/actions" .github/.toolkit/.github/
      cp -R "$RUNNER_TEMP/toolkit/scripts" "$RUNNER_TEMP/toolkit/schemas" "$RUNNER_TEMP/toolkit/prompts" .github/.toolkit/
      echo ".github/.toolkit/" >> .git/info/exclude
  - name: Level 1, deterministic proposals
    uses: ./.github/.toolkit/.github/actions/level-1
    with:
      output: /tmp/gh-aw/level-1
  - name: The pull requests to improve, one branch each
    env:
      GH_TOKEN: ${{ github.token }}
      # The pull request the `ai-examples` label was put on; empty when started by hand: then every open one.
      PULL_REQUEST: ${{ github.event.pull_request.number || inputs.item_number }}
    run: |
      # The agent improves the pull request already open for an API, level 1's or its own, instead of opening another:
      # the checkout fetched the branches; this lists which pull request is open for which API, and makes its branch a
      # local branch.
      bash .github/.toolkit/scripts/open-pull-requests.sh "$PULL_REQUEST" > /tmp/gh-aw/open-pull-requests.json
      for branch in $(jq -r '.[].branch' /tmp/gh-aw/open-pull-requests.json); do
        git branch -f "$branch" "refs/remotes/origin/$branch"
      done
      git rev-parse HEAD > /tmp/gh-aw/base-commit
      cat /tmp/gh-aw/open-pull-requests.json

tools:
  edit:
  bash:
    - "cat"
    - "ls"
    - "find apis"
    - "jq"
    - "git status"
    - "git diff"
    - "git switch:*"
    - "git merge:*"
    - "git add:*"
    - "git commit:*"
    - "python3 .github/.toolkit/scripts/merge-examples.py:*"
  github:
    toolsets: [repos, pull_requests]

safe-outputs:
  create-pull-request:
    title-prefix: "[examples] "
    # `ai-generated` marks what the AI wrote: the examples file of an API is shared with level 1 and with people, so
    # the pull request, not the file, says that a person must review it.
    labels: [examples, ai-generated]
    draft: true
    max: 5
    # The examples and metadata files of each API, apis/<api>/<api>.{examples,metadata}.yaml; the judge checks the
    # exact names.
    allowed-files:
      - "apis/*/*.examples.yaml"
      - "apis/*/*.metadata.yaml"
  # The agent adds commits to the pull request still open for an API, level 1's or its own (append only, never a
  # force push), then rewrites only its own section of the description: level 1 rewrites the rest at each run and keeps
  # that section. Only pull requests of the examples, by their title prefix and label. The judge below checks these
  # commits like a new branch.
  push-to-pull-request-branch:
    target: "*"
    required-title-prefix: "[examples] "
    required-labels: [examples]
    if-no-changes: ignore
    max: 5
  update-pull-request:
    target: "*"
    required-title-prefix: "[examples] "
    required-labels: [examples]
    title: false
    operation: replace-island
    max: 5
  # A pull request the agent changed says so, whoever opened it.
  add-labels:
    target: "*"
    allowed: [ai-generated]
    max: 5
  # The agent's branches are judged before any pull request exists or moves: only apis/<api>/<api>.examples.yaml may change,
  # then the lint, then Microcks. A failure fails the detection job, and gh-aw opens no pull request. Microcks runs on
  # the runner, outside the agent's sandbox.
  threat-detection:
    post-steps:
      - name: Fetch the toolkit
        env:
          GH_TOKEN: ${{ secrets.TOOLKIT_TOKEN || github.token }}
          FETCH_TOOLKIT: *fetch-toolkit
        run: |
          bash -c "$FETCH_TOOLKIT" -- "${{ github.aw.import-inputs.toolkit-repository }}" "${{ github.aw.import-inputs.toolkit-ref }}" "$RUNNER_TEMP/toolkit"
      - name: Lint, then Microcks, judge the agent's examples
        env:
          # Reads the branches of the pull requests the agent adds commits to.
          GH_TOKEN: ${{ github.token }}
        run: |
          pip install --quiet pyyaml jsonschema
          export MICROCKS_URL=$(bash "$RUNNER_TEMP/toolkit/scripts/start-microcks.sh")
          bash "$RUNNER_TEMP/toolkit/scripts/judge-agent-output.sh" "$GITHUB_WORKSPACE" /tmp/gh-aw /tmp/gh-aw/judgement
---

# Improve the API examples of this repository

You improve the Microcks APIExamples of this repository, one API at a time, so that its mocks tell a coherent and
believable story. Level 1 already ran before you: it proposed deterministic examples and wrote a manifest of what each
API holds and lacks. After you, a lint (Spectral, the Microcks schemas) then Microcks judge your files: a malformed file
or an example that contradicts its contract fails the run and no pull request is opened.

## What you read

- `/tmp/gh-aw/level-1/manifest.json`: per API, its operations with their declared responses, the examples the
  repository holds (`existing`), the examples level 1 proposes (`proposed`), those no examples file holds yet (`new`)
  and the `gaps` of each operation: `no-example`, `no-error-response`, `placeholder-values`.
- `/tmp/gh-aw/level-1/<api>/examples.yaml`: the APIExamples level 1 proposes for that API, and `report.txt`, its
  coverage report.
- `apis/<api>/openapi.yaml` (the contract, never changed) and the APIExamples files beside it.
- `/tmp/gh-aw/open-pull-requests.json`: the pull requests of the examples still open, level 1's or yours, one per API
  at most (see below).

## What you change

When a person put the `ai-examples` label on a pull request, `/tmp/gh-aw/open-pull-requests.json` holds that pull
request alone: improve its API only, on its branch, and open no other pull request. Otherwise, pick at most
${{ github.aw.import-inputs.max-apis }} APIs, those with the most gaps first. For each one, improve the
single file `apis/<api>/<api>.examples.yaml` in place, then open one pull request for that API alone, or update the one
still open. When the rules
call for a dispatcher, write it in `apis/<api>/<api>.metadata.yaml`. Never touch `openapi.yaml`, another APIMetadata
file or any other examples file: the judge refuses a branch that changes another file.

First bring in the examples level 1 proposes that no examples file of the API holds yet (the `new` of the manifest):
`python3 .github/.toolkit/scripts/merge-examples.py /tmp/gh-aw/level-1/<api>/examples.yaml apis/<api>` adds them to
`apis/<api>/<api>.examples.yaml`, creating it when needed, without changing an example already there. Then improve the
file.

Read `.github/.toolkit/prompts/improve-examples-rules.md` first and follow it: these rules are shared with the local
skill, so that an agent improves examples the same way on any platform.

## The pull request

One pull request per API, never two: you improve the one still open, level 1's or yours, instead of opening another.
`/tmp/gh-aw/open-pull-requests.json` lists them, `{api, number, branch}` each, their branches already fetched as local
branches; `/tmp/gh-aw/base-commit` holds the commit of the base branch.

- **An API whose pull request is open:** `git switch <branch>`, then `git merge --no-edit <base commit>` so that it
  holds what the base gained since (a merge, never a rebase: a person may have pushed there). Improve the file there,
  keeping what a person or level 1 wrote on that branch unless the rules say to correct it, `git add` it, `git commit`,
  then call `push_to_pull_request_branch` with that `branch` and `pull_request_number`, `update_pull_request` with the
  same number and your section of the body, and `add_labels` with `ai-generated`. When nothing needs to change, push
  nothing. Then `git switch --detach <base commit>` before the next API.
- **An API with no open pull request** (only when started by hand): improve its file on the base branch, then call
  `create_pull_request` on its own branch `examples/<api>`; it is labelled `ai-generated`, which tells reviewers the AI
  wrote it. Title: the API's title and what changed in a few words.

Body, in English, starting with the line `Generated by AI, review needed.`: a table with one row per example added or
changed (operation, name, status, why), then the gaps of the manifest it closes. On an open pull request, your body is
your own section of its description, kept apart from what level 1 writes: describe everything you changed on that pull
request, not only this run. If no API needs a change, call `noop` with the reason.
