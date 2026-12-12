#!/usr/bin/env bash
# After a successful level 1, starts the repository's AI workflow on the default branch, when it can run:
# on github.com with the COPILOT_GITHUB_TOKEN secret, on GHE.com with the job's Copilot permission. Otherwise it says
# what to add and starts nothing, rather than leaving an AI run that fails.
# Env: AI_WORKFLOW (file name of the AI workflow, empty = none), COPILOT_TOKEN_SET, COPILOT_REQUESTS (true|false),
# GITHUB_REPOSITORY, DEFAULT_BRANCH, GH_TOKEN (actions: write).
set -euo pipefail

if [ -z "${AI_WORKFLOW:-}" ]; then
  exit 0
fi
if [ "${COPILOT_TOKEN_SET:-false}" != true ] && [ "${COPILOT_REQUESTS:-false}" != true ]; then
  echo "::notice::$AI_WORKFLOW not started: add the COPILOT_GITHUB_TOKEN secret (github.com), or give the workflow the copilot-requests permission (GHE.com)."
  exit 0
fi
gh api -X POST "repos/$GITHUB_REPOSITORY/actions/workflows/$AI_WORKFLOW/dispatches" -f "ref=$DEFAULT_BRANCH"
echo "$AI_WORKFLOW started on $DEFAULT_BRANCH."
