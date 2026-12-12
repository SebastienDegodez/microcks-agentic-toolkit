#!/usr/bin/env bash
# The pull requests the agent improves, as JSON [{api, number, branch}]: the one the `ai-examples` label was put on
# when a number is given, otherwise every open pull request of the examples (level 1's and the agent's alike). Only
# pull requests titled "[examples] ", labelled `examples`, from a branch of this repository (never a fork), and that
# change the files of one API.
# Usage: open-pull-requests.sh [pull request number]. Needs GH_TOKEN and GITHUB_REPOSITORY.
set -euo pipefail

select='select(.title | startswith("[examples] ")) | select([.labels[].name] | index("examples"))
        | select(.head.repo.full_name == .base.repo.full_name) | "\(.number) \(.head.ref)"'
if [ $# -gt 0 ] && [ -n "$1" ]; then
  pulls=$(gh api "repos/$GITHUB_REPOSITORY/pulls/$1" --jq "$select")
else
  pulls=$(gh api "repos/$GITHUB_REPOSITORY/pulls?state=open&per_page=100" --jq ".[] | $select")
fi

result="[]"
while read -r number branch; do
  [ -n "$number" ] || continue
  api=$(gh api "repos/$GITHUB_REPOSITORY/pulls/$number/files?per_page=100" --jq '.[].filename' \
    | awk -F/ '$1 == "apis" && NF == 3 { print $2; exit }')
  [ -n "$api" ] || continue
  result=$(jq -c --arg api "$api" --argjson number "$number" --arg branch "$branch" \
    '. + [{api: $api, number: $number, branch: $branch}]' <<< "$result")
done <<< "$pulls"
echo "$result"
