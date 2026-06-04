#!/usr/bin/env bash
# Bring up Dependency Track via docker compose.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
COMPOSE_FILE="${ROOT}/labs/lab-8-dependency-track/docker-compose.yml"

for tool in docker; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "ERROR: '$tool' is not on PATH." >&2
        exit 1
    fi
done

echo "→ Starting Dependency Track (this can take 60-90 s on first run)"
docker compose -f "${COMPOSE_FILE}" up -d

echo
echo "Waiting for the API server to report ready..."
for i in $(seq 1 60); do
    if http --check-status --print=hb GET http://localhost:8089/api/version 2>/dev/null | grep -q version; then
        echo "  ✓ API is ready."
        break
    fi
    sleep 2
done

echo
echo "Frontend:  http://localhost:8088   (default login admin / admin)"
echo "API:       http://localhost:8089"
