#!/usr/bin/env bash
# Refuses any `uses:` that does not name a full commit SHA: actions, reusable workflows and gh-aw imports, in the
# workflows, the composite actions, the compiled .lock.yml files and the examples a repository copies. Local
# references (./…) and docker:// images are left alone.
#
#   check-pinned-actions.sh <repository>
#
# Exits   1 and names each file and reference when one is not pinned.
set -euo pipefail

repository=$(cd "$1" && pwd)
. "$(cd "$(dirname "$0")" && pwd)/lib/ci.sh"
found=0
while IFS=: read -r file line reference; do
  if [ -n "${GITHUB_ACTIONS:-}${TF_BUILD:-}" ]; then
    ci_error "Unpinned reference" "$reference: pin it to a full commit SHA (40 hex characters)" "${file#"$repository"/}"
  fi
  echo "${file#"$repository"/}:$line $reference"
  found=1
done < <(grep -rnoE --include='*.yml' --include='*.yaml' --include='*.md' \
           'uses: *["'"'"']?[^ "'"'"'./][^ "'"'"']*@[^ "'"'"']+' \
           "$repository/.github" "$repository/examples" 2>/dev/null \
         | sed -E 's/uses: *["'"'"']?//; s/["'"'"']$//' \
         | grep -vE '@[0-9a-f]{40}$' | grep -v 'docker://' || true)
exit "$found"
