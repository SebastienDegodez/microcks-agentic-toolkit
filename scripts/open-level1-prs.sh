#!/usr/bin/env bash
# The last step, once check-branches.sh has run the checks of each branch: pushes the branch and opens its pull
# request on GitHub or Azure Repos, one per API, as a draft labelled `examples`, the result of every check in its
# description. A branch whose lint failed is not proposed: its files are malformed. A branch Microcks rejects is proposed with the label
# `needs-values`: level 1 invents no value for a required field it cannot resolve (no example, no dictionary entry), so
# a person, a team dictionary or the level 2 agent completes it.
#
# A pull request already open is updated in place, never replaced: its branch is pushed only when it moved, without
# force (level1-branches.sh built it on top of the pull request's branch), and its description and the label
# `needs-values` follow the checks of this run, so a person who completed the values sees the label go.
#
#   open-level1-prs.sh <repository> <level 1 output>
#
# Needs   FORGE: github (default) or azure-devops, and what scripts/forge/<forge>.sh needs; BASE_BRANCH, the branch the
#         pull requests target (default: the branch checked out in <repository>); a git remote `origin` it can push to.
set -euo pipefail

repository=$(cd "$1" && pwd)
output=$(cd "$2" && pwd)
here=$(cd "$(dirname "$0")" && pwd)
. "$here/lib/ci.sh"
. "$here/forge/${FORGE:-github}.sh"
base=${BASE_BRANCH:-$(git -C "$repository" rev-parse --abbrev-ref HEAD)}
base=${base#refs/heads/}
failed=0

while read -r api branch mode; do
  [ -n "$api" ] || continue
  lint=$(jq -r .lint "$output/$api/checks.json")
  microcks=$(jq -r .microcks "$output/$api/checks.json")
  if [ "$lint" != passed ]; then
    ci_error "Lint refuses the level 1 proposal for $api" \
      "$(if [ "$mode" = new ]; then echo "no pull request opened"; else echo "its pull request is left as it was"; fi)"
    continue
  fi
  verdict=passed
  labels=(examples)
  if [ "$microcks" != passed ]; then
    verdict=rejected
    labels+=(needs-values)
    ci_warning "Microcks rejects the level 1 proposal for $api" "the pull request is labelled needs-values"
  fi
  body=$output/$api/pull-request.md
  cat > "$body" <<BODY
Level 1 proposes deterministic examples for \`$api\`, drawn by \`foundry generate\` (API Foundry) from the contract and the
seed of \`.foundry/config.yaml\`. It adds to \`apis/$api/$api.examples.yaml\` only the examples no examples file of the API
holds yet ($(jq -r --arg api "$api" '[.apis[] | select(.name == $api) | .operations[] | (.new // [])[]] | length' "$output/manifest.json") here): every example already there, written by a person or improved by the agent, is kept as it is.

$(jq -r '"API Foundry `\(.foundry.commit)`, techniques: \(.foundry.techniques | join(", "))."' "$output/manifest.json")

Checks run before this pull request, in order:

1. **Lint: passed.** Spectral on the contract, the Microcks v1alpha1 schema on every examples and metadata file.
2. **Microcks: $verdict.** $(if [ "$verdict" = passed ]; then echo "Imported with the other examples of the API, no contradiction with the contract."; else echo "Level 1 invents no value it cannot resolve; complete these examples before merging:"; fi)

$(if [ "$verdict" = rejected ]; then jq -r '.apis[] | .failures[] | "- `\(.operation // "import")` \(.example // ""): \(.message | gsub("\n"; "; "))"' "$output/$api/judgement/judgement.json"; fi)

| Operation | Gaps before |
| --- | --- |
$(jq -r --arg api "$api" '.apis[] | select(.name == $api) | .operations[] | "| `\(.key)` | \(if (.gaps | length) == 0 then "none" else (.gaps | join(", ")) end) |"' "$output/manifest.json")

Coverage report:

\`\`\`
$(grep -v '^Written: ' "$output/$api/report.txt")
\`\`\`

Put the \`ai-examples\` label on this pull request to have the AI improve these examples here, in the same file; it
writes its own section below and labels the pull request \`ai-generated\`.
BODY
  title="[examples] $api: level 1 proposals"
  if [ "$mode" != new ]; then
    [ "$mode" = unchanged ] || git -C "$repository" push -q origin "$branch"
    forge_pr_update "$branch" "$title" "$body"
    if [ "$verdict" = rejected ]; then forge_pr_label "$branch" add needs-values; else forge_pr_label "$branch" remove needs-values; fi
    echo "$api: pull request already open, $(if [ "$mode" = update ]; then echo "branch pushed and "; fi)description and labels updated"
    continue
  fi
  git -C "$repository" push -q --force origin "$branch"
  if ! number=$(forge_pr_create "$branch" "$base" "$title" "$body" "${labels[@]}" \
      2> "$output/$api/create.err"); then
    cat "$output/$api/create.err" >&2
    ci_error "No pull request for $api" "branch $branch is pushed, but the forge refused the pull request: $(forge_refusal_hint "$output/$api/create.err")"
    failed=1
    continue
  fi
  echo "$api: pull request #$number opened"
done < "$output/branches.txt"
exit "$failed"
