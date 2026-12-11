#!/usr/bin/env bash
# Judges what the level 2 agent wants to deliver, before any pull request exists: each branch of its git bundles (or
# each patch) is applied on a copy of the repository; it may only add or change apis/<api>/<api>.examples.yaml and
# apis/<api>/<api>.metadata.yaml files (never a contract, a person's APIMetadata file or another examples file); then it is linted, then judged by Microcks when the
# lint passes. Runs in the threat-detection job of gh-aw, whose failure stops the safe outputs: no pull request is
# opened for a run that changes another file or that the lint or Microcks rejects.
#
# A bundle that adds commits to a pull request already open is built on that pull request's branch: the judge fetches
# the branches of `origin` first (with GH_TOKEN, when set, for a private repository), then judges everything the branch
# holds that its base does not, the commits of earlier runs and of people included.
#
#   judge-agent-output.sh <repository> <agent output directory> <output directory>
#
# Needs   MICROCKS_URL, like microcks-check.sh, and what lint.sh needs.
set -euo pipefail

repository=$(cd "$1" && pwd)
agent=$2
mkdir -p "$3"
output=$(cd "$3" && pwd)
here=$(cd "$(dirname "$0")" && pwd)
failed=0

judge() { # <label> <worktree> <base commit>
  local refused
  # Only the examples and metadata files of each API, added or changed: `A` or `M`, at apis/<api>/<api>.examples.yaml
  # or apis/<api>/<api>.metadata.yaml.
  refused=$(git -C "$2" diff --no-renames --name-status "$3" HEAD \
    | awk -F '\t' '{ split($2, part, "/") } !(($1 == "A" || $1 == "M") && part[1] == "apis" && length(part) == 3 && (part[3] == part[2] ".examples.yaml" || part[3] == part[2] ".metadata.yaml"))')
  if [ -n "$refused" ]; then
    echo "Refusing $1: the agent may only change apis/<api>/<api>.examples.yaml and apis/<api>/<api>.metadata.yaml, not:"
    printf '%s\n' "$refused" | sed 's/^/  /'
    failed=1
    return
  fi
  echo "Linting $1"
  if ! bash "$here/lint.sh" "$2" "$output/$1/lint"; then
    failed=1
    return
  fi
  echo "Judging $1"
  bash "$here/microcks-check.sh" "$2" "$output/$1/judgement" || failed=1
}

shopt -s nullglob
if git -C "$repository" remote get-url origin > /dev/null 2>&1; then
  auth=()
  if [ -n "${GH_TOKEN:-}" ]; then
    auth=(-c "http.extraheader=AUTHORIZATION: basic $(printf 'x-access-token:%s' "$GH_TOKEN" | base64 -w0)")
  fi
  unshallow=()
  [ "$(git -C "$repository" rev-parse --is-shallow-repository)" = true ] && unshallow=(--unshallow)
  git -C "$repository" "${auth[@]}" fetch -q "${unshallow[@]}" origin '+refs/heads/*:refs/remotes/origin/*' \
    || echo "Cannot fetch the branches of origin: a bundle built on a pull request's branch will not apply" >&2
fi
for bundle in "$agent"/aw-*.bundle; do
  git -C "$repository" fetch -q "$bundle" '+refs/heads/*:refs/judge/*'
done
for ref in $(git -C "$repository" for-each-ref --format='%(refname)' refs/judge/); do
  label=${ref#refs/judge/}
  worktree=$(mktemp -d)
  git -C "$repository" worktree add -q --detach "$worktree" "$ref"
  judge "${label//\//-}" "$worktree" "$(git -C "$repository" merge-base HEAD "$ref")"
done
for patch in "$agent"/aw-*.patch; do
  label=$(basename "$patch" .patch)
  worktree=$(mktemp -d)
  git -C "$repository" worktree add -q --detach "$worktree" HEAD
  git -C "$worktree" -c user.name=judge -c user.email=judge@localhost am -q --3way "$patch"
  judge "$label" "$worktree" "$(git -C "$repository" rev-parse HEAD)"
done
exit "$failed"
