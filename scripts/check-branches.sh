#!/usr/bin/env bash
# The checks before a pull request, in order, on each branch level1-branches.sh prepared: the lint first, then, only
# when the lint passes, the Microcks judgement of that API alone.
#
#   check-branches.sh <repository> <level 1 output>
#
# Needs   what lint.sh and microcks-check.sh need (MICROCKS_URL).
# Writes  <output>/<api>/checks.json ({"lint": "passed|failed", "microcks": "passed|failed|skipped"}), with the
#         reports of each check under <output>/<api>/lint/ and <output>/<api>/judgement/.
set -euo pipefail

repository=$(cd "$1" && pwd)
output=$(cd "$2" && pwd)
here=$(cd "$(dirname "$0")" && pwd)

while read -r api branch _; do
  [ -n "$api" ] || continue
  worktree=$(mktemp -d)
  git -C "$repository" worktree add -q --detach "$worktree" "$branch"
  lint=passed microcks=skipped
  bash "$here/lint.sh" "$worktree" "$output/$api/lint" "$api" > /dev/null || lint=failed
  if [ "$lint" = passed ]; then
    microcks=passed
    bash "$here/microcks-check.sh" "$worktree" "$output/$api/judgement" "$api" > /dev/null || microcks=failed
  fi
  git -C "$repository" worktree remove --force "$worktree"
  jq -n --arg lint "$lint" --arg microcks "$microcks" '{lint: $lint, microcks: $microcks}' > "$output/$api/checks.json"
  echo "$api: lint $lint, Microcks $microcks"
done < "$output/branches.txt"
