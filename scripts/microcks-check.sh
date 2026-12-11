#!/usr/bin/env bash
# The judge shared by both levels: imports each API of a contracts repository into a Microcks, with every APIExamples
# and APIMetadata file beside its contract, then has Microcks test its own mock against the contract (OPEN_API_SCHEMA).
# An example whose response contradicts the contract fails its API.
#
#   microcks-check.sh <repository> <output directory> [<api>]
#
# With <api>, only that API is judged.
#
# Needs   MICROCKS_URL (an uber Microcks without authentication, as a CI service runs it), curl, jq, python3 with PyYAML.
# Writes  <output>/judgement.json, <output>/judgement.md
# Exits   1 when an API failed to import or its test failed.
set -euo pipefail

repository=$(cd "$1" && pwd)
mkdir -p "$2"
output=$(cd "$2" && pwd)
microcks=${MICROCKS_URL:?MICROCKS_URL is required}
# Microcks tests its mock from inside its own container.
inner=${MICROCKS_INNER_URL:-http://localhost:8080}
. "$(cd "$(dirname "$0")" && pwd)/lib/ci.sh"

upload() { # <file> <main: true|false>
  curl -sS --fail-with-body -F "file=@$1" "$microcks/api/artifact/upload?mainArtifact=$2"
}

kind_of() { # <yaml file> → its Microcks kind (APIExamples, APIMetadata), empty for anything else
  python3 -c 'import sys, yaml; d = yaml.safe_load(open(sys.argv[1], encoding="utf-8")); print(d.get("kind", "") if isinstance(d, dict) else "")' "$1"
}

examples_in() { # <api dir> → how many named examples its APIExamples files hold
  python3 - "$1" <<'PY'
import sys, yaml, pathlib
count = 0
for path in pathlib.Path(sys.argv[1]).glob("*.yaml"):
    document = yaml.safe_load(path.read_text(encoding="utf-8"))
    if isinstance(document, dict) and document.get("kind") == "APIExamples":
        count += sum(len(examples or {}) for examples in (document.get("operations") or {}).values())
print(count)
PY
}

run_test() { # <service name:version> <tested endpoint> → the finished test result
  local id result started=false tries=0
  id=$(jq -n --arg service "$1" --arg endpoint "$2" '{serviceId: $service, testEndpoint: $endpoint, runnerType: "OPEN_API_SCHEMA", timeout: 10000}' \
      | curl -sS --fail-with-body -H 'Content-Type: application/json' -d @- "$microcks/api/tests" | jq -r .id)
  # A test reads inProgress=false for a moment before it starts: wait until it has run, then until it ends.
  # Never more than 30 s for one test.
  for _ in $(seq 1 60); do
    sleep 0.5
    result=$(curl -sS --fail-with-body "$microcks/api/tests/$id")
    if [ "$(jq -r .inProgress <<<"$result")" = "true" ]; then started=true; continue; fi
    if $started || jq -e '[.testCaseResults[]?.testStepResults | length] | add > 0' <<<"$result" > /dev/null; then break; fi
    # A test that never shows itself running and has played nothing after 5 s will not play anything.
    [ "$tries" -ge 10 ] && break
    tries=$((tries + 1))
  done
  printf '%s' "$result"
}

forget() { # <contract> → deletes what an earlier judgement imported for this API, so that no example of it mixes in
  local key id
  key=$(python3 -c 'import sys, yaml; i = (yaml.safe_load(open(sys.argv[1], encoding="utf-8")) or {}).get("info") or {}; print(f"{i.get(\"title\", \"\")}:{i.get(\"version\", \"\")}")' "$1" 2>/dev/null) || return 0
  id=$(curl -sS "$microcks/api/services?page=0&size=1000" | jq -r --arg key "$key" '.[]? | select("\(.name):\(.version)" == $key) | .id')
  [ -z "$id" ] || curl -sS -X DELETE "$microcks/api/services/$id" > /dev/null
}

judge() { # <api dir> → one JSON object
  local dir=$1 api service result
  api=$(basename "$dir")
  forget "$dir/openapi.yaml"
  if ! service=$(upload "$dir/openapi.yaml" true 2>&1); then
    jq -n --arg api "$api" --arg reason "$service" '{name: $api, success: false, failures: [{operation: null, message: ("import refused: " + $reason)}]}'
    return
  fi
  for file in "$dir"/*.yaml; do
    [ "$file" = "$dir/openapi.yaml" ] && continue
    case "$(kind_of "$file")" in
      APIExamples|APIMetadata)
        if ! reason=$(upload "$file" false 2>&1); then
          jq -n --arg api "$api" --arg reason "$(basename "$file"): $reason" '{name: $api, success: false, failures: [{operation: null, message: ("import refused: " + $reason)}]}'
          return
        fi ;;
    esac
  done
  local name=${service%:*} version=${service##*:} path held
  # Microcks writes the spaces of a mock path as `+` (`/rest/API+Pastry+-+2.0/2.0.0`).
  path="$(jq -rn --arg v "$name" '$v|@uri|gsub("%20";"+")')/$(jq -rn --arg v "$version" '$v|@uri|gsub("%20";"+")')"
  # A Microcks that has just started, or a mock just re-imported, can run a test with no request at all: the test is
  # run again while it played none of the examples the service holds.
  held=$(examples_in "$dir")
  for _ in 1 2 3 4 5; do
    result=$(run_test "$service" "$inner/rest/$path")
    if [ "$held" = 0 ] || jq -e '[.testCaseResults[]?.testStepResults | length] | add > 0' <<<"$result" > /dev/null; then
      break
    fi
    sleep 2
  done
  # An API that played no example and holds none in its files (nor inline in its contract) has nothing that could
  # contradict its contract.
  jq --arg api "$api" --arg service "$service" --argjson held "$held" '{
      name: $api,
      service: $service,
      examples: $held,
      success: (.success == true or (([.testCaseResults[]?.testStepResults | length] | add // 0) == 0 and $held == 0)),
      operations: [.testCaseResults[]? | {operation: .operationName, success, examples: [.testStepResults[]? | .requestName]}],
      failures: [.testCaseResults[]? | .operationName as $op | .testStepResults[]? | select(.success == false)
                 | {operation: $op, example: .requestName, message: (.message | rtrimstr("\n"))}]
    }' <<<"$result"
}

results=()
only=${3:-}
for dir in "$repository"/apis/*/; do
  [ -e "$dir/openapi.yaml" ] || continue
  [ -z "$only" ] || [ "$(basename "$dir")" = "$only" ] || continue
  results+=("$(judge "${dir%/}")")
done
printf '%s\n' "${results[@]}" | jq -s '{apis: .}' > "$output/judgement.json"

{
  echo "## Microcks judgement"
  echo
  echo "| API | Result | Failures |"
  echo "| --- | --- | --- |"
  jq -r '.apis[] | "| \(.name) | \(if .success then "passed" else "failed" end) | \([.failures[] | "\(.operation // "import") \(.example // ""): \(.message)"] | join("<br>")) |"' "$output/judgement.json"
} > "$output/judgement.md"
ci_summary "$output/judgement.md"

jq -r '.apis[] | select(.success | not) | .name as $api | .failures[]
         | [$api, "\(.operation // "import") \(.example // ""): \(.message | gsub("\n"; "; "))"] | @tsv' "$output/judgement.json" |
  while IFS=$'\t' read -r api message; do ci_error "Microcks rejected $api" "$message"; done
jq -e 'all(.apis[]; .success)' "$output/judgement.json" > /dev/null
