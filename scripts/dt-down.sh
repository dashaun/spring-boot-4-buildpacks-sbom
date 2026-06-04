#!/usr/bin/env bash
# Tear down Dependency Track. Pass --wipe to also remove the volume.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
COMPOSE_FILE="${ROOT}/labs/lab-8-dependency-track/docker-compose.yml"

if [[ "${1:-}" == "--wipe" ]]; then
    echo "→ docker compose down -v (deletes the dtrack data volume)"
    docker compose -f "${COMPOSE_FILE}" down -v
else
    echo "→ docker compose down (keeps the data volume)"
    docker compose -f "${COMPOSE_FILE}" down
fi
