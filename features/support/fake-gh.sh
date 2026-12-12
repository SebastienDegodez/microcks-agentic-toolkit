#!/usr/bin/env bash
# gh standing in for GitHub in the scenarios: answers `gh api <path>` from $FAKE_GH/responses/<path>.json (the path
# with `/`, `?`, `&` and `=` made `_`), applies --jq with jq like gh does, writes down every call in $FAKE_GH/calls.log
# and the body a PATCH sends in $FAKE_GH/patched-body.md.
set -euo pipefail
printf '%s\n' "$*" >> "$FAKE_GH/calls.log"
shift # api
method=GET path= filter=
while [ $# -gt 0 ]; do
  case "$1" in
    -X) method=$2; shift 2 ;;
    --jq) filter=$2; shift 2 ;;
    -F|-f)
      case "$2" in body=@*) cp "${2#body=@}" "$FAKE_GH/patched-body.md" ;; esac
      shift 2 ;;
    *) path=$1; shift ;;
  esac
done
[ "$method" = GET ] || exit 0
response="$FAKE_GH/responses/$(printf '%s' "$path" | tr '/?&=' '____').json"
[ -f "$response" ] || { echo "fake gh: no response for $path" >&2; exit 1; }
if [ -n "$filter" ]; then jq -r "$filter" "$response"; else cat "$response"; fi
