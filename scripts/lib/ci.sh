# The few words the scripts say to the CI that runs them, in the dialect of that CI: GitHub Actions, Azure Pipelines,
# or a terminal. Sourced, never run.
#
#   ci_error <title> <message> [<file>]     an error annotation
#   ci_warning <title> <message> [<file>]   a warning annotation
#   ci_summary <markdown file>              adds a report to the run's summary page

ci_annotate() { # <error|warning> <title> <message> [<file>]
  local level=$1 title=$2 message=$3 file=${4:-}
  if [ -n "${GITHUB_ACTIONS:-}" ]; then
    echo "::$level ${file:+file=$file,}title=$title::$message"
  elif [ -n "${TF_BUILD:-}" ]; then
    echo "##vso[task.logissue type=$level${file:+;sourcepath=$file}]$title: $message"
  else
    echo "$level: $title: $message${file:+ ($file)}" >&2
  fi
}

ci_error() { ci_annotate error "$@"; }
ci_warning() { ci_annotate warning "$@"; }

ci_summary() { # <markdown file>
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    cat "$1" >> "$GITHUB_STEP_SUMMARY"
  elif [ -n "${TF_BUILD:-}" ]; then
    echo "##vso[task.uploadsummary]$1"
  fi
}
