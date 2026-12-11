#!/usr/bin/env bash
# Level 1 from end to end, on any CI: proposals, one branch per API, the checks of each branch (lint, then Microcks),
# one pull request per API.
#
#   propose.sh <repository> <output directory>
#
# Needs   FOUNDRY_BIN (build-foundry.sh), what check-branches.sh and open-level1-prs.sh need. Without MICROCKS_URL,
#         starts Microcks with start-microcks.sh.
# Exits   1 when a contract could not be proposed or a pull request could not be opened; the other APIs still are.
set -euo pipefail

repository=$1
mkdir -p "$2"
output=$(cd "$2" && pwd)
here=$(cd "$(dirname "$0")" && pwd)
failed=0

bash "$here/level1.sh" "$repository" "$output" || failed=1
bash "$here/level1-branches.sh" "$repository" "$output"
if [ -s "$output/branches.txt" ]; then
  export MICROCKS_URL=${MICROCKS_URL:-$(bash "$here/start-microcks.sh")}
  bash "$here/check-branches.sh" "$repository" "$output"
  bash "$here/open-level1-prs.sh" "$repository" "$output" || failed=1
fi
exit "$failed"
