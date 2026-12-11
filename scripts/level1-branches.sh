#!/usr/bin/env bash
# Turns the proposals of level 1 into one local git branch per API, ready to push as a pull request: branch
# `level-1/<api>` adds or updates apis/<api>/foundry.examples.yaml, and nothing else. An API whose proposal is already in
# the repository gets no branch, so a merged proposal is not proposed again.
#
#   level1-branches.sh <repository> <level 1 output>
#
# Writes  <output>/branches.txt, one `<api> <branch>` per line.
set -euo pipefail

repository=$(cd "$1" && pwd)
output=$(cd "$2" && pwd)
header="# Proposed by API Foundry (level 1), review needed."
base=$(git -C "$repository" rev-parse HEAD)
: > "$output/branches.txt"

for proposal in "$output"/*/examples.yaml; do
  [ -e "$proposal" ] || continue
  api=$(basename "$(dirname "$proposal")")
  path="apis/$api/foundry.examples.yaml"
  wanted=$(mktemp)
  { echo "$header"; cat "$proposal"; } > "$wanted"
  if git -C "$repository" cat-file -e "$base:$path" 2>/dev/null \
      && cmp -s "$wanted" <(git -C "$repository" show "$base:$path"); then
    echo "$api: its level 1 proposal is already in the repository"
    continue
  fi
  branch="level-1/$api"
  worktree=$(mktemp -d)
  git -C "$repository" worktree add -q -B "$branch" "$worktree" "$base"
  cp "$wanted" "$worktree/$path"
  git -C "$worktree" add "$path"
  git -C "$worktree" -c user.name="${GIT_AUTHOR_NAME:-github-actions[bot]}" \
      -c user.email="${GIT_AUTHOR_EMAIL:-41898282+github-actions[bot]@users.noreply.github.com}" \
      commit -q -m "examples($api): level 1 proposals from API Foundry"
  git -C "$repository" worktree remove --force "$worktree"
  echo "$api $branch" >> "$output/branches.txt"
  echo "$api: branch $branch prepared"
done
