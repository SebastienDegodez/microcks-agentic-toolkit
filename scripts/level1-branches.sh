#!/usr/bin/env bash
# Turns the proposals of level 1 into one local git branch per API, ready to push as a pull request: branch
# `level-1/<api>` adds to apis/<api>/<api>.examples.yaml the examples no examples file of the API holds yet, and changes
# nothing else (merge-examples.py): an example already there, a person's or the agent's, is never overwritten. An API
# with nothing new gets no branch, so a merged proposal is not proposed again, even once a person corrected it.
#
# A re-run updates the pull request still open for an API instead of opening another: the branch starts from that pull
# request's branch, takes in the base (a merge, never a rebase), then the new examples on top, so that what a person
# committed there stays. That API is listed even when nothing is new: its checks run again and the pull request's
# description and labels follow them; the branch is pushed only when it moved.
#
#   level1-branches.sh <repository> <level 1 output>
#
# Needs   for a re-run, a git remote `origin` and what scripts/forge/<FORGE>.sh needs to find an open pull request.
# Writes  <output>/branches.txt, one `<api> <branch> <new|update|unchanged>` per line.
set -euo pipefail

repository=$(cd "$1" && pwd)
output=$(cd "$2" && pwd)
here=$(cd "$(dirname "$0")" && pwd)
. "$here/lib/ci.sh"
base=$(git -C "$repository" rev-parse HEAD)
: > "$output/branches.txt"
bot=(-c user.name="${GIT_AUTHOR_NAME:-github-actions[bot]}"
     -c user.email="${GIT_AUTHOR_EMAIL:-41898282+github-actions[bot]@users.noreply.github.com}")

# The pull request of <branch> is open: its branch is on `origin` and the forge says so. Without a remote, or a forge
# that cannot answer, it is not.
pull_request_open() { # <branch>
  git -C "$repository" ls-remote --exit-code -q origin "refs/heads/$1" > /dev/null 2>&1 || return 1
  ( . "$here/forge/${FORGE:-github}.sh" && forge_pr_is_open "$1" ) 2> /dev/null
}

for proposal in "$output"/*/examples.yaml; do
  [ -e "$proposal" ] || continue
  api=$(basename "$(dirname "$proposal")")
  path="apis/$api/$api.examples.yaml"
  branch="level-1/$api"
  worktree=$(mktemp -d)
  mode=new
  if pull_request_open "$branch"; then
    mode=update
    # A CI checkout is shallow (one commit): the merge needs the history down to the common ancestor.
    if [ "$(git -C "$repository" rev-parse --is-shallow-repository)" = true ]; then
      git -C "$repository" fetch -q --unshallow origin
    fi
    git -C "$repository" fetch -q origin "+refs/heads/$branch:refs/remotes/origin/$branch"
    git -C "$repository" worktree add -q --detach "$worktree" "refs/remotes/origin/$branch"
    if ! merged=$(git -C "$worktree" "${bot[@]}" merge -q --no-edit "$base" 2>&1); then
      conflicts=$(git -C "$worktree" diff --name-only --diff-filter=U | paste -sd ' ')
      git -C "$worktree" merge --abort 2> /dev/null || true
      ci_warning "Level 1 cannot update the pull request of $api" \
        "$(if [ -n "$conflicts" ]; then echo "$branch conflicts with the base branch on $conflicts: resolve it by hand, level 1 updates it again on its next run"; else echo "merging the base branch into $branch failed: $merged"; fi)"
      git -C "$repository" worktree remove --force "$worktree"
      continue
    fi
  else
    git -C "$repository" worktree add -q --detach "$worktree" "$base"
  fi
  if ! added=$(python3 "$here/merge-examples.py" "$proposal" "$worktree/apis/$api" 2>&1); then
    ci_warning "Level 1 cannot add its proposals for $api" "$added"
    git -C "$repository" worktree remove --force "$worktree"
    continue
  fi
  if [ -n "$(git -C "$worktree" status --porcelain -- "$path")" ]; then
    git -C "$worktree" add "$path"
    git -C "$worktree" "${bot[@]}" commit -q -m "examples($api): level 1 proposals from API Foundry"
  elif [ "$mode" = new ]; then
    echo "$api: every example level 1 proposes is already in the repository"
    git -C "$repository" worktree remove --force "$worktree"
    continue
  fi
  # The pull request moves only when its examples file changes: taking in the base alone would push at every run.
  if [ "$mode" = update ] && git -C "$worktree" diff --quiet "refs/remotes/origin/$branch" HEAD -- "$path"; then
    mode=unchanged
    git -C "$worktree" checkout -q "refs/remotes/origin/$branch"
  fi
  git -C "$worktree" switch -q -C "$branch"
  git -C "$repository" worktree remove --force "$worktree"
  echo "$api $branch $mode" >> "$output/branches.txt"
  case $mode in
    new) echo "$api: branch $branch prepared, $added to $path" ;;
    update) echo "$api: pull request of $branch open, updated with $added" ;;
    unchanged) echo "$api: pull request of $branch open, nothing new to push; its checks run again" ;;
  esac
done
