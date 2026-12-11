# Pull requests on Azure Repos, through its REST API. Sourced by level1-branches.sh and open-level1-prs.sh.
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

forge_pr_number() { # <branch> → the id of its active pull request
  azure_call GET "pullrequests?searchCriteria.sourceRefName=refs/heads/$1&searchCriteria.status=active&api-version=7.1" \
    | jq -r '.value[0].pullRequestId'
}

azure_description() { # <body file> → the description, cut to the 4,000 characters Azure Repos accepts
  jq -Rs 'if length > 4000 then .[0:3950] + "\n\n(cut, see the pipeline run)" else . end' "$1"
}

forge_pr_update() { # <branch> <title> <body file>
  local request
  request=$(mktemp)
  jq -n --arg title "$2" --argjson description "$(azure_description "$3")" '{title: $title, description: $description}' > "$request"
  azure_call PATCH "pullrequests/$(forge_pr_number "$1")?api-version=7.1" "$request" > /dev/null
}

forge_pr_label() { # <branch> add|remove <label>; removing a label the pull request does not carry is no error
  local id request
  id=$(forge_pr_number "$1")
  if [ "$2" = add ]; then
    request=$(mktemp)
    jq -n --arg name "$3" '{name: $name}' > "$request"
    azure_call POST "pullrequests/$id/labels?api-version=7.1" "$request" > /dev/null
  else
    azure_call DELETE "pullrequests/$id/labels/$(jq -rn --arg l "$3" '$l | @uri')?api-version=7.1" > /dev/null 2>&1 || true
  fi
}

forge_pr_create() { # <branch> <base> <title> <body file> <label>... → prints the pull request id
  local branch=$1 base=$2 title=$3 body=$4 request
  shift 4
  request=$(mktemp)
  jq -n --arg branch "$branch" --arg base "$base" --arg title "$title" --argjson description "$(azure_description "$body")" \
    --args '{sourceRefName: "refs/heads/\($branch)", targetRefName: "refs/heads/\($base)", title: $title,
             description: $description, isDraft: true, labels: [$ARGS.positional[] | {name: .}]}' "$@" > "$request"
  azure_call POST "pullrequests?api-version=7.1" "$request" | jq -r .pullRequestId
}

forge_refusal_hint() { # <stderr file of the refused creation>
  if grep -qi 'TF401027\|permission' "$1"; then
    echo "give the project's build service Contribute to pull requests on this repository"
  else
    echo "see the log above"
  fi
}
