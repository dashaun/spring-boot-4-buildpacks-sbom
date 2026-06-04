#!/usr/bin/env bash
# Build lab-5-buildpack-info as a Paketo CNB v3 OCI image, push it to a registry,
# then `cf10 push` it as a docker image.
#
# On Apple Silicon, pass -Dspring-boot.build-image.imagePlatform=linux/amd64 so the
# manifest AND every helper binary (bellsoft-liberica, ca-certificates, spring-boot)
# come out amd64. If you've been switching between native arm64 and cross-platform
# builds, purge pack's per-image cache first or stale arm64 layers can leak in.
#
# Env:
#   IMAGE    override the default image name (default docker.io/dashaun/lab-5-buildpack-info:0.0.1-SNAPSHOT)
#   PLATFORM override the target platform (default linux/amd64)

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="${ROOT}/labs/lab-5-buildpack-info"
MANIFEST="${ROOT}/labs/lab-7-cf-v3/manifest-v3.yml"
IMAGE="${IMAGE:-docker.io/dashaun/lab-5-buildpack-info:0.0.1-SNAPSHOT}"
PLATFORM="${PLATFORM:-linux/amd64}"

for tool in cf10 docker; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "ERROR: '$tool' is not on PATH." >&2
        exit 1
    fi
done

# Defensive cache purge — only fires if there's a previous local build of THIS image.
# Different image targets can otherwise reuse each other's cache layers and the wrong
# host-arch helper binaries leak in (only matters when you toggle platforms).
PROJECT_ID=$(echo "${IMAGE}" | sed 's#.*/##; s/:.*//')
CACHE_VOLS=$(docker volume ls --format '{{.Name}}' | grep -F "${PROJECT_ID}" || true)
if [[ -n "${CACHE_VOLS}" ]]; then
    echo "→ Purging pack cache volumes for ${PROJECT_ID}"
    echo "${CACHE_VOLS}" | xargs -r docker volume rm >/dev/null
fi

echo "→ Building ${PLATFORM} OCI image ${IMAGE} via spring-boot:build-image"
(cd "${APP_DIR}" && ./mvnw -DskipTests spring-boot:build-image \
    -Dspring-boot.build-image.imageName="${IMAGE}" \
    -Dspring-boot.build-image.imagePlatform="${PLATFORM}")

echo "→ Verifying image architecture"
ARCH=$(docker image inspect "${IMAGE}" --format '{{.Architecture}}/{{.Os}}')
echo "  ${ARCH}"
if [[ "${ARCH}" != "amd64/linux" ]]; then
    echo "  ! expected amd64/linux for TAS. Check DOCKER_DEFAULT_PLATFORM and your pack cache." >&2
fi

echo "→ docker push ${IMAGE}"
docker push "${IMAGE}"

echo "→ Verifying CF target"
cf10 target

echo "→ cf10 push -f ${MANIFEST}"
(cd "$(dirname "${MANIFEST}")" && cf10 push -f "$(basename "${MANIFEST}")")

APP_NAME="lab-5-buildpack-info-v3"
ROUTE="$(cf10 app "${APP_NAME}" 2>/dev/null | awk '/^routes:/ {print $2}')"
echo
echo "✓ Deployed."
echo "  App:   ${APP_NAME}"
echo "  Image: ${IMAGE}"
echo "  Route: https://${ROUTE}"
echo
echo "Verify:"
echo "  http https://${ROUTE}/hello"
echo "  http --check-status -a admin:changeme GET https://${ROUTE}/actuator/info | jq '.buildpackSbom'"
