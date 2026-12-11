# Pull requests on GitHub (github.com or GHE.com), through the gh command line. Sourced by open-level1-prs.sh.
# Needs GH_TOKEN (contents and pull requests: write) and GITHUB_REPOSITORY; gh finds the host from GH_HOST or the remote.

forge_pr_is_open() { # <branch>
  [ "$(gh api "repos/$GITHUB_REPOSITORY/pulls?state=open&head=${GITHUB_REPOSITORY%%/*}:$1" --jq length)" != 0 ]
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
