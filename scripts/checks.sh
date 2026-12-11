#!/usr/bin/env bash
# The checks of a contracts repository, in order: the lint, then, only when the lint passes, the Microcks judgement.
# What the continuous integration of a pull request runs, on any CI, and what a person runs on a laptop.
#
#   checks.sh <repository> <output directory> [<api>]
#
# Needs   what lint.sh and microcks-check.sh need. Without MICROCKS_URL, starts Microcks with start-microcks.sh.
# Writes  <output>/lint/ and <output>/judgement/ reports.
# Exits   1 when the lint or Microcks refuses the repository.
set -euo pipefail

repository=$1
mkdir -p "$2"
output=$(cd "$2" && pwd)
api=${3:-}
here=$(cd "$(dirname "$0")" && pwd)

echo "Lint"
if ! bash "$here/lint.sh" "$repository" "$output/lint" $api; then
  echo "Microcks not run: the lint failed"
  exit 1
fi
echo "Microcks judgement"
MICROCKS_URL=${MICROCKS_URL:-$(bash "$here/start-microcks.sh")} bash "$here/microcks-check.sh" "$repository" "$output/judgement" $api
