#!/usr/bin/env bash
# The `foundry` command line of API Foundry that level 1 runs, at a pinned commit, built Native AOT. Two steps, so that
# the CI installs between them the .NET SDK the sources' global.json names (setup-dotnet on GitHub, UseDotNet on Azure
# Pipelines):
#
#   build-foundry.sh fetch <commit> <sources directory>
#   build-foundry.sh build <sources directory> <output directory>
set -euo pipefail

case "$1" in
  fetch)
    git init -q "$3"
    git -C "$3" fetch -q --depth 1 https://github.com/sebastiendegodez/api-foundry "$2"
    git -C "$3" checkout -q FETCH_HEAD
    ;;
  build)
    # The SDK may be newer than the one API Foundry was checked with: its new analyzer warnings must not stop the build
    # of a pinned tool.
    dotnet publish "$2/src/Foundry.Cli" -c Release -o "$3" -nologo -p:RunAnalyzers=false -p:TreatWarningsAsErrors=false
    # The commit the command line was built from, beside it: level 1 writes it in its summary and pull requests.
    git -C "$2" rev-parse HEAD > "$3/foundry.commit"
    ;;
  *) echo "usage: build-foundry.sh fetch <commit> <sources> | build <sources> <output>" >&2; exit 2 ;;
esac
