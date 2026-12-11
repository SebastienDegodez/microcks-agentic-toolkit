#!/usr/bin/env bash
# Turns the proposals of level 1 into one local git branch per API, ready to push as a pull request: branch
# `level-1/<api>` adds to apis/<api>/<api>.examples.yaml the examples no examples file of the API holds yet, and changes
# nothing else (merge-examples.py): an example already there, a person's or the agent's, is never overwritten. An API
# with nothing new gets no branch, so a merged proposal is not proposed again, even once a person corrected it.
#
#   level1-branches.sh <repository> <level 1 output>
#
# Writes  <output>/branches.txt, one `<api> <branch>` per line.
set -euo pipefail

repository=$(cd "$1" && pwd)
output=$(cd "$2" && pwd)
here=$(cd "$(dirname "$0")" && pwd)
. "$here/lib/ci.sh"
base=$(git -C "$repository" rev-parse HEAD)
: > "$output/branches.txt"

for proposal in "$output"/*/examples.yaml; do
  [ -e "$proposal" ] || continue
  api=$(basename "$(dirname "$proposal")")
  path="apis/$api/$api.examples.yaml"
  branch="level-1/$api"
  worktree=$(mktemp -d)
  git -C "$repository" worktree add -q --detach "$worktree" "$base"
  if ! added=$(python3 "$here/merge-examples.py" "$proposal" "$worktree/apis/$api" 2>&1); then
    ci_warning "Level 1 cannot add its proposals for $api" "$added"
    git -C "$repository" worktree remove --force "$worktree"
    continue
  fi
  if [ -z "$(git -C "$worktree" status --porcelain -- "$path")" ]; then
    echo "$api: every example level 1 proposes is already in the repository"
    git -C "$repository" worktree remove --force "$worktree"
    continue
  fi
  git -C "$worktree" switch -q -C "$branch"
  git -C "$worktree" add "$path"
  git -C "$worktree" -c user.name="${GIT_AUTHOR_NAME:-github-actions[bot]}" \
      -c user.email="${GIT_AUTHOR_EMAIL:-41898282+github-actions[bot]@users.noreply.github.com}" \
      commit -q -m "examples($api): level 1 proposals from API Foundry"
  git -C "$repository" worktree remove --force "$worktree"
  echo "$api $branch" >> "$output/branches.txt"
  echo "$api: branch $branch prepared, $added to $path"
done
