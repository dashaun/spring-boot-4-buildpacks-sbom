#!/usr/bin/env bash
# Upload a CycloneDX SBOM to Dependency Track.
#
# Usage:
#   ./scripts/dt-upload-sbom.sh <project-name> <project-version> <path-to-sbom.cdx.json>
#
# Required env:
#   DT_API_KEY     a Dependency Track API key with BOM_UPLOAD + PROJECT_CREATION_UPLOAD
# Optional env:
#   DT_API_URL     default http://localhost:8089

set -euo pipefail

PROJECT="${1:-}"
VERSION="${2:-}"
SBOM_FILE="${3:-}"

if [[ -z "${PROJECT}" || -z "${VERSION}" || -z "${SBOM_FILE}" ]]; then
    echo "Usage: $0 <project-name> <project-version> <path-to-sbom.cdx.json>" >&2
    exit 1
fi

if [[ -z "${DT_API_KEY:-}" ]]; then
    cat >&2 <<EOF
ERROR: DT_API_KEY is not set.
Generate one in the Dependency Track UI:
  Administration → Access Management → Teams → "Automation" → API Keys
  Grant: BOM_UPLOAD, PROJECT_CREATION_UPLOAD, VIEW_PORTFOLIO
EOF
    exit 1
fi

if [[ ! -f "${SBOM_FILE}" ]]; then
    echo "ERROR: SBOM file not found: ${SBOM_FILE}" >&2
    exit 1
fi

DT_API_URL="${DT_API_URL:-http://localhost:8089}"

echo "→ Uploading ${SBOM_FILE} to ${DT_API_URL}"
echo "  project: ${PROJECT}  version: ${VERSION}"

# Multipart upload — auto-creates the project on first upload because the
# API key has PROJECT_CREATION_UPLOAD.
http --ignore-stdin --check-status --print=b -f POST "${DT_API_URL}/api/v1/bom" \
    "X-Api-Key:${DT_API_KEY}" \
    projectName="${PROJECT}" \
    projectVersion="${VERSION}" \
    autoCreate=true \
    bom@"${SBOM_FILE}"

echo
echo "✓ Uploaded. View it at ${DT_API_URL/8089/8088}/projects"
