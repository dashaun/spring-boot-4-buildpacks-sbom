#!/usr/bin/env bash
# Build lab-5-buildpack-info as a jar, then `cf10 push` it with the v2 classic
# Java buildpack to Tanzu Platform. Prints the route on success.
#
# Requires: cf10 on PATH, already targeted (cf10 target).

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="${ROOT}/labs/lab-5-buildpack-info"
MANIFEST="${ROOT}/labs/lab-6-cf-v2/manifest-v2.yml"

if ! command -v cf10 >/dev/null 2>&1; then
    echo "ERROR: cf10 is not on PATH. (This repo intentionally avoids the v8 'cf' binary.)" >&2
    exit 1
fi

echo "→ Building jar in ${APP_DIR}"
(cd "${APP_DIR}" && ./mvnw -DskipTests -q package)

echo "→ Verifying CF target"
cf10 target

echo "→ Pushing with v2 manifest: ${MANIFEST}"
(cd "$(dirname "${MANIFEST}")" && cf10 push -f "$(basename "${MANIFEST}")")

APP_NAME="lab-5-buildpack-info-v2"
ROUTE="$(cf10 app "${APP_NAME}" 2>/dev/null | awk '/^routes:/ {print $2}')"
echo
echo "✓ Deployed."
echo "  App:   ${APP_NAME}"
echo "  Route: https://${ROUTE}"
echo
echo "Verify:"
echo "  http https://${ROUTE}/hello"
echo "  http --check-status -a admin:changeme GET https://${ROUTE}/actuator/info | jq '.buildpackSbom'"
