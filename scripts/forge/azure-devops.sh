# Pull requests on Azure Repos, through its REST API. Sourced by open-level1-prs.sh.
# Needs   SYSTEM_ACCESSTOKEN (the build service needs Contribute and Contribute to pull requests on the repository),
#         SYSTEM_COLLECTIONURI, SYSTEM_TEAMPROJECT, BUILD_REPOSITORY_ID: Azure Pipelines sets them.

azure_repository() {
  echo "${SYSTEM_COLLECTIONURI%/}/$(jq -rn --arg p "$SYSTEM_TEAMPROJECT" '$p | @uri')/_apis/git/repositories/$BUILD_REPOSITORY_ID"
}

azure_call() { # <method> <path and query> [<json body file>]
  curl -sS --fail-with-body -X "$1" -H "Authorization: Bearer $SYSTEM_ACCESSTOKEN" -H "Content-Type: application/json" \
    ${3:+--data-binary @"$3"} "$(azure_repository)/$2"
}

forge_pr_is_open() { # <branch>
  [ "$(azure_call GET "pullrequests?searchCriteria.sourceRefName=refs/heads/$1&searchCriteria.status=active&api-version=7.1" \
    | jq .count)" != 0 ]
}

forge_pr_create() { # <branch> <base> <title> <body file> <label>... → prints the pull request id
  local branch=$1 base=$2 title=$3 body=$4 request
  shift 4
  request=$(mktemp)
  # Azure Repos refuses a description over 4,000 characters.
  jq -n --arg branch "$branch" --arg base "$base" --arg title "$title" --rawfile body "$body" \
    --args '{sourceRefName: "refs/heads/\($branch)", targetRefName: "refs/heads/\($base)", title: $title,
             description: (if ($body | length) > 4000 then $body[0:3950] + "\n\n(cut, see the pipeline run)" else $body end),
             isDraft: true, labels: [$ARGS.positional[] | {name: .}]}' "$@" > "$request"
  azure_call POST "pullrequests?api-version=7.1" "$request" | jq -r .pullRequestId
}

forge_refusal_hint() { # <stderr file of the refused creation>
  if grep -qi 'TF401027\|permission' "$1"; then
    echo "give the project's build service Contribute to pull requests on this repository"
  else
    echo "see the log above"
  fi
}
