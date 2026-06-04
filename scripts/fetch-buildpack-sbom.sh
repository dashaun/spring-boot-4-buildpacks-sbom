#!/usr/bin/env bash
# Fetch the buildpack SBOM info from a deployed app on Tanzu Platform.
#
# Usage:
#   ./scripts/fetch-buildpack-sbom.sh <app-name>
#
# Prints:
#   1. /actuator/info -> buildpackSbom listing
#   2. The raw content of each found SBOM file (via cf10 ssh + cat)
#
# Useful for verifying that v2 and v3 deploys produce different lineage outputs.

set -euo pipefail

APP="${1:-}"
if [[ -z "${APP}" ]]; then
    echo "Usage: $0 <app-name>" >&2
    exit 1
fi

ROUTE="$(cf10 app "${APP}" | awk '/^routes:/ {print $2}')"
if [[ -z "${ROUTE}" ]]; then
    echo "Could not find a route for ${APP}" >&2
    exit 1
fi

USER_NAME="${ACTUATOR_USER:-admin}"
PASS="${ACTUATOR_PASSWORD:-changeme}"

echo "→ /actuator/info on https://${ROUTE}"
http --check-status --print=b -a "${USER_NAME}:${PASS}" GET "https://${ROUTE}/actuator/info" \
    | jq '.buildpackSbom'

echo
echo "→ Files reported by the contributor:"
PATHS=$(http --check-status --print=b -a "${USER_NAME}:${PASS}" GET "https://${ROUTE}/actuator/info" \
    | jq -r '.buildpackSbom.files[].path' || true)

if [[ -z "${PATHS}" ]]; then
    echo "  (none)"
    exit 0
fi

mkdir -p ./.cache/sbom
i=0
while IFS= read -r p; do
    [[ -z "${p}" ]] && continue
    i=$((i+1))
    OUT="./.cache/sbom/${APP}-$(printf '%02d' "${i}")-$(basename "${p}")"
    echo "  • ${p}  →  ${OUT}"
    cf10 ssh "${APP}" -c "cat '${p}'" > "${OUT}" 2>/dev/null || echo "    ! failed to fetch (cf ssh disabled?)"
done <<< "${PATHS}"

echo
echo "Saved to ./.cache/sbom/. Feed any of them to trivy or upload to Dependency Track."
