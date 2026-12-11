#!/usr/bin/env bash
# Prints the path of the microcks-agentic-toolkit for the contracts repository in the current directory: the
# repository itself when it is the toolkit, otherwise a copy fetched at a pinned commit into .github/.toolkit/, ignored
# by git.
#
# Reads   TOOLKIT_URL (default https://github.com/SebastienDegodez/microcks-agentic-toolkit) and TOOLKIT_REF (default:
#         the `toolkit-ref:` the repository's workflows pin, so that the laptop runs the same toolkit as the CI).
#         A private toolkit is read with the person's git credentials.
set -euo pipefail

if [ -e scripts/level1.sh ] && [ -e prompts/improve-examples-rules.md ]; then
  pwd
  exit 0
fi
url=${TOOLKIT_URL:-https://github.com/SebastienDegodez/microcks-agentic-toolkit}
ref=${TOOLKIT_REF:-$(grep -rhoE --include='*.yml' --include='*.md' 'toolkit-ref: *[0-9a-f]{40}' .github/workflows 2>/dev/null \
  | grep -oE '[0-9a-f]{40}' | sort -u | head -n 1 || true)}
if [ -z "$ref" ]; then
  echo "No toolkit commit: set TOOLKIT_REF, or pin toolkit-ref in the repository's workflows." >&2
  exit 1
fi
into=.github/.toolkit
wanted=$ref
if ! [[ $ref =~ ^[0-9a-f]{40}$ ]]; then
  wanted=$(git ls-remote "$url" "$ref" | cut -f1 | head -n 1)
fi
if [ ! -e "$into/scripts/level1.sh" ] || [ "$(git -C "$into" rev-parse HEAD 2>/dev/null)" != "$wanted" ]; then
  rm -rf "$into"
  git init -q "$into"
  git -C "$into" fetch -q --depth 1 "$url" "$ref"
  git -C "$into" checkout -q FETCH_HEAD
  grep -qx '.github/.toolkit/' .git/info/exclude 2>/dev/null || echo '.github/.toolkit/' >> .git/info/exclude
fi
cd "$into" && pwd
