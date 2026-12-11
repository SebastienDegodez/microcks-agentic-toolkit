#!/usr/bin/env bash
# Starts the Microcks the checks judge with, an uber image without authentication, and waits until it answers. The same
# on GitHub Actions, Azure Pipelines and a laptop: a plain `docker run`, no CI service.
#
#   start-microcks.sh
#
# Reads   MICROCKS_IMAGE (default quay.io/microcks/microcks-uber:latest-native), MICROCKS_PORT (default 8080).
# Prints  the URL to give the checks as MICROCKS_URL.
set -euo pipefail

image=${MICROCKS_IMAGE:-quay.io/microcks/microcks-uber:latest-native}
port=${MICROCKS_PORT:-8080}
name=microcks-checks-$port

docker rm -f "$name" > /dev/null 2>&1 || true
docker run -d --name "$name" -p "$port:8080" "$image" > /dev/null
for _ in $(seq 1 120); do
  if curl -sf "http://localhost:$port/api/health" > /dev/null; then
    echo "http://localhost:$port"
    exit 0
  fi
  sleep 1
done
docker logs "$name" >&2
echo "Microcks did not answer on port $port" >&2
exit 1
