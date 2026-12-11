#!/usr/bin/env bash
# The lint of the checks before a pull request: each contract with Spectral, its OpenAPI rules and the Microcks ruleset
# pinned in lint/package.json; each APIExamples and APIMetadata file against the Microcks v1alpha1 schema. Errors fail
# the API and name its file; warnings (a missing Microcks convention) are reported without failing it.
#
#   lint.sh <repository> <output directory> [<api>]
#
# Needs   Node.js and npm (the pinned Spectral is installed on first use), python3 with PyYAML and jsonschema.
# Writes  <output>/lint.json, <output>/lint.md
# Exits   1 when an API has a problem.
set -euo pipefail

repository=$(cd "$1" && pwd)
mkdir -p "$2"
output=$(cd "$2" && pwd)
only=${3:-}
here=$(cd "$(dirname "$0")" && pwd)
. "$here/lib/ci.sh"
linter="$here/lint"
[ -x "$linter/node_modules/.bin/spectral" ] || npm ci --prefix "$linter" --silent --no-audit --no-fund > /dev/null
spectral="$linter/node_modules/.bin/spectral"

spectral_dir=$(mktemp -d)
trap 'rm -rf "$spectral_dir"' EXIT
for dir in "$repository"/apis/*/; do
  api=$(basename "$dir")
  [ -z "$only" ] || [ "$api" = "$only" ] || continue
  [ -e "$dir/openapi.yaml" ] || continue
  # Spectral exits 1 when it finds an error; its JSON report is what counts.
  "$spectral" lint --quiet -r "$linter/spectral.yaml" -f json -o "$spectral_dir/$api.json" "$dir/openapi.yaml" > /dev/null 2>&1 || true
  [ -s "$spectral_dir/$api.json" ] || echo '[{"code": "spectral", "message": "Spectral could not read the contract", "severity": 0}]' > "$spectral_dir/$api.json"
done

python3 "$here/lint.py" "$repository" "$spectral_dir" "$here/../schemas" "$output" "$only"
ci_summary "$output/lint.md"
jq -r '.apis[] | (.problems[] | ["error", .file, .message]), (.warnings[] | ["warning", .file, .message]) | @tsv' \
    "$output/lint.json" | while IFS=$'\t' read -r level file message; do ci_annotate "$level" Lint "$message" "$file"; done
jq -e 'all(.apis[]; .success)' "$output/lint.json" > /dev/null
