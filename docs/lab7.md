<!-- .slide: data-background-color="#191e1e" -->

# Lab 7

### cf push --docker-image — Paketo CNB v3

`labs/lab-7-cf-v3/` — Tanzu Platform, OCI image push

Notes:
**~7 min** — this is the payoff for the new material. The contrast with Lab 6 is the slide. Have *both* `jq` outputs side-by-side if you can.

```bash
# Build the image with Paketo Buildpacks (CNB v3)
(cd labs/lab-5-buildpack-info && \
   ./mvnw -DskipTests spring-boot:build-image)

# Push it (handles the Apple Silicon cross-build dance)
./scripts/cf-push-v3.sh

ROUTE="lab-5-buildpack-info-v3.apps.tas-ndc.kuhn-labs.com"
http --check-status -a admin:changeme GET \
    "https://${ROUTE}/actuator/info" | jq '.buildpackSbom'
```

---

## Different push, different lineage

```yaml
# manifest-v3.yml
applications:
  - name: lab-5-buildpack-info-v3
    memory: 1G
    docker:
      image: docker.io/dashaun/lab-5-buildpack-info:0.0.1-SNAPSHOT
    env:
      SPRING_PROFILES_ACTIVE: cf
      BUILDPACK_SBOM_SCAN_ROOTS:
        "/layers/sbom/launch,/layers/sbom/build,/home/vcap/app/META-INF/sbom"
      ACTUATOR_PASSWORD: changeme
```

CF Diego runs the image directly. No buildpack runs at push time — **all the staging happened on your laptop** when you ran `spring-boot:build-image`.

---

## What Paketo writes to `/layers/sbom/launch/`

```text
/layers/sbom/launch/
├── buildpacksio_lifecycle/launcher/sbom.cdx.json     # the CNB launcher itself
├── buildpacksio_lifecycle/launcher/sbom.spdx.json
├── buildpacksio_lifecycle/launcher/sbom.syft.json
├── paketo-buildpacks_bellsoft-liberica/helper/sbom.syft.json
├── paketo-buildpacks_bellsoft-liberica/jre/sbom.syft.json
├── paketo-buildpacks_ca-certificates/helper/sbom.syft.json
├── paketo-buildpacks_executable-jar/sbom.cdx.json    # ← the big one
├── paketo-buildpacks_executable-jar/sbom.syft.json
├── paketo-buildpacks_spring-boot/helper/sbom.syft.json
└── paketo-buildpacks_spring-boot/spring-cloud-bindings/sbom.syft.json
```

**Ten SBOMs**, three formats (CycloneDX, SPDX, Syft), five contributing buildpacks.

---

## What the contributor reports

```json
{
  "lineage": "v3-cnb",
  "found": 10,
  "files": [
    {
      "path": "/layers/sbom/launch/paketo-buildpacks_executable-jar/sbom.cdx.json",
      "format": "CycloneDX",
      "buildpackId": "paketo-buildpacks_executable-jar",
      "cyclonedx": {
        "bomFormat": "CycloneDX",
        "specVersion": "1.6",
        "componentCount": 103
      }
    },
    /* + 9 more */
  ]
}
```

103 components for the executable-jar buildpack alone — vs **56** for the application SBOM. The platform shipped almost twice as much code as you did.

---

## Apple Silicon → linux/amd64

```bash
# Build on an arm64 Mac, deploy to amd64 Diego cells:
./mvnw -DskipTests spring-boot:build-image \
    -Dspring-boot.build-image.imagePlatform=linux/amd64
```

That one flag flips the image manifest *and* every helper binary
(bellsoft-liberica, ca-certificates, spring-boot, the CNB launcher) to
`x86-64`. Verify:

```bash
docker image inspect <img> --format '{{.Architecture}}/{{.Os}}'
# amd64/linux
```

> **Gotcha** if you've been toggling builds: `pack` keeps per-image volume caches
> (`pack-cache-<project>-*`). When you switch the target platform, stale arm64
> layers can leak in. `scripts/cf-push-v3.sh` purges them defensively.

---

## Side by side

|                     | Lab 6 — v2 classic | Lab 7 — Paketo CNB |
|---------------------|---|---|
| Push command        | `cf10 push` | `cf10 push --docker-image` |
| Build happens       | on the cell | on your laptop |
| Buildpack lineage   | `v2-classic` | `v3-cnb` |
| SBOMs on disk       | **1** | **10** |
| Components surfaced | 56 (your app) | 56 + 103 + 11 + ... |
| Formats             | CycloneDX | CycloneDX + SPDX + Syft |

The platform decision (v2 vs v3) **determines what you can audit**.

Notes:
- Land the punchline here. Don't argue v2 is bad — argue that switching to v3 gets you the JRE inventory **for free**, in a format Trivy and DT both speak.
