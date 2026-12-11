#!/usr/bin/env bash
# Level 1: proposes deterministic APIExamples for every API of a contracts repository, with the `foundry generate`
# command line of API Foundry, then writes the manifest of the components it found for the level 2 agent.
#
#   level1.sh <repository> <output directory>
#
# Reads   <repository>/apis/<api>/openapi.yaml, <repository>/.foundry/ (seed, dictionaries)
# Runs    every design technique of `foundry generate` (FOUNDRY_TECHNIQUES, space separated, to narrow them).
# Writes  <output>/<api>/examples.yaml, <output>/<api>/report.txt, <output>/manifest.json, <output>/summary.md
# Exits   1 when a contract could not be read or a proposal failed its checks; the other APIs are still proposed.
set -euo pipefail

repository=$(cd "$1" && pwd)
mkdir -p "$2"
output=$(cd "$2" && pwd)
foundry=${FOUNDRY_BIN:-foundry}
here=$(cd "$(dirname "$0")" && pwd)
. "$here/lib/ci.sh"
# Every technique, not only the standard ones (nominal, declared-error): the limits and the partitions of each field too.
read -r -a techniques <<< "${FOUNDRY_TECHNIQUES:-nominal declared-error boundary-values equivalence-partitions}"
technique_options=()
for technique in "${techniques[@]}"; do technique_options+=(--technique "$technique"); done
# The commit of API Foundry that runs, written beside the binary by build-foundry.sh; unknown for another binary.
foundry_path=$(command -v "$foundry" || true)
foundry_commit=$(cat "$(dirname "${foundry_path:-.}")/foundry.commit" 2>/dev/null || echo unknown)
printf '%s\n%s\n' "$foundry_commit" "${techniques[*]}" > "$output/foundry.txt"

# foundry names the team space after its folder, which must be a slug: run in a work folder named after the team.
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
team="$work/contracts"
mkdir -p "$team"
cp -R "$repository/.foundry" "$team/.foundry"

failures="$output/failures.tsv"
: > "$failures"
for contract in "$repository"/apis/*/openapi.yaml; do
  [ -e "$contract" ] || continue
  api=$(basename "$(dirname "$contract")")
  rm -rf "${output:?}/$api" "$work/out"
  mkdir -p "$output/$api"
  if "$foundry" generate --contract "$contract" --team-space "$team" --output-directory "$work/out" --lang en "${technique_options[@]}" \
      > "$output/$api/report.txt" 2>&1; then
    find "$work/out" -name '*.examples.yaml' -exec mv {} "$output/$api/examples.yaml" \;
    python3 "$here/accept-headers.py" "$contract" "$output/$api/examples.yaml"
  else
    printf '%s\t%s\n' "$api" "$(tail -n 1 "$output/$api/report.txt")" >> "$failures"
  fi
done

python3 "$here/manifest.py" "$repository" "$output"

ci_summary "$output/summary.md"
if [ -s "$failures" ]; then
  while IFS=$'\t' read -r api reason; do ci_error "Level 1 refused $api" "$reason"; done < "$failures"
  exit 1
fi
