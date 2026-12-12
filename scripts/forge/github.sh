# Pull requests on GitHub (github.com or GHE.com), through the gh command line. Sourced by level1-branches.sh and
# open-level1-prs.sh.
# Needs GH_TOKEN (contents and pull requests: write) and GITHUB_REPOSITORY; gh finds the host from GH_HOST or the remote.

forge_pr_is_open() { # <branch>
  [ "$(gh api "repos/$GITHUB_REPOSITORY/pulls?state=open&head=${GITHUB_REPOSITORY%%/*}:$1" --jq length)" != 0 ]
}

forge_pr_number() { # <branch> → the number of its open pull request
  gh api "repos/$GITHUB_REPOSITORY/pulls?state=open&head=${GITHUB_REPOSITORY%%/*}:$1" --jq '.[0].number'
}

forge_pr_update() { # <branch> <title> <body file>; keeps the sections the agent wrote in the description
  local number body
  number=$(forge_pr_number "$1")
  body=$(mktemp)
  cp "$3" "$body"
  # gh-aw writes the agent's section between <!-- gh-aw-island-start:<workflow> --> and <!-- gh-aw-island-end:… -->.
  gh api "repos/$GITHUB_REPOSITORY/pulls/$number" --jq '.body // ""' | awk '
    /<!-- gh-aw-island-start:/ { inside = 1; if (!seen++) printf "\n" }
    inside { print }
    /<!-- gh-aw-island-end:/ { inside = 0 }' >> "$body"
  gh api -X PATCH "repos/$GITHUB_REPOSITORY/pulls/$number" -f title="$2" -F body=@"$body" > /dev/null
}

forge_pr_label() { # <branch> add|remove <label>; removing a label the pull request does not carry is no error
  local number
  number=$(forge_pr_number "$1")
  if [ "$2" = add ]; then
    gh api "repos/$GITHUB_REPOSITORY/issues/$number/labels" -f "labels[]=$3" > /dev/null
  else
    gh api -X DELETE "repos/$GITHUB_REPOSITORY/issues/$number/labels/$3" > /dev/null 2>&1 || true
  fi
}

forge_pr_create() { # <branch> <base> <title> <body file> <label>... → prints the pull request number
  local branch=$1 base=$2 title=$3 body=$4 number label args=()
  shift 4
  number=$(gh api "repos/$GITHUB_REPOSITORY/pulls" -f title="$title" -f head="$branch" -f base="$base" \
    -F body=@"$body" -F draft=true --jq .number) || return 1
  for label in "$@"; do args+=(-f "labels[]=$label"); done
  gh api "repos/$GITHUB_REPOSITORY/issues/$number/labels" "${args[@]}" > /dev/null || true
  echo "$number"
}

forge_refusal_hint() { # <stderr file of the refused creation>
  if grep -q 'not permitted to create' "$1"; then
    echo "enable Settings > Actions > General > Allow GitHub Actions to create and approve pull requests"
  else
    echo "see the log above"
  fi
}
