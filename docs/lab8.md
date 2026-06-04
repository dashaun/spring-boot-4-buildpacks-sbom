<!-- .slide: data-background-color="#191e1e" -->

# Lab 8

### Dependency Track ingests everything

`labs/lab-8-dependency-track/` — UI `8088`, API `8089`

Notes:
**~10 min** — the closing demo. Have DT already up (`./scripts/dt-up.sh` in the background during Lab 5). Show two projects appearing in the UI: one for the app SBOM, one for the largest Paketo SBOM. Click through to the vulnerability page if there's anything to show.

```bash
./scripts/dt-up.sh                     # 60-90 s first time
# Sign in: admin / admin → force-change → mint API key
export DT_API_KEY="odt_xxxx"

./scripts/dt-upload-sbom.sh lab-5-app 0.0.1-SNAPSHOT \
    labs/lab-5-buildpack-info/target/classes/META-INF/sbom/application.cdx.json

# Pull a buildpack SBOM out of the v3 image and upload it too
docker create dashaun/lab-5-buildpack-info:0.0.1-SNAPSHOT > /tmp/cid
docker export "$(cat /tmp/cid)" | tar -C /tmp -xf - \
    layers/sbom/launch/paketo-buildpacks_executable-jar/sbom.cdx.json
docker rm "$(cat /tmp/cid)" > /dev/null

./scripts/dt-upload-sbom.sh lab-5-buildpack-paketo-executable-jar v3 \
    /tmp/layers/sbom/launch/paketo-buildpacks_executable-jar/sbom.cdx.json

open http://localhost:8088
```

---

## docker-compose

```yaml
# labs/lab-8-dependency-track/docker-compose.yml
services:
  dtrack-apiserver:
    image: dependencytrack/apiserver:latest
    ports: ["8089:8080"]
    volumes: [ "dtrack-apiserver-data:/data" ]
    deploy:
      resources:
        limits: { memory: 8G }

  dtrack-frontend:
    image: dependencytrack/frontend:latest
    ports: ["8088:8080"]
    environment:
      API_BASE_URL: "http://localhost:8089"
    depends_on: [ dtrack-apiserver ]

volumes:
  dtrack-apiserver-data:
```

Bound to `8088`/`8089` on purpose — labs 1-4 already use `8081`-`8084`/`9083`-`9084`.

---

## First-run bootstrap

```bash
./scripts/dt-up.sh           # waits for /api/version to be ready

open http://localhost:8088
# 1. admin / admin
# 2. force password change (required)
# 3. Administration → Access Management → Teams → Automation → API Keys → "+"
# 4. Grant PROJECT_CREATION_UPLOAD (BOM_UPLOAD is already there)
# 5. Copy the key

export DT_API_KEY="odt_xxxxxxxx_xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"
```

---

## Upload via the API

```bash
# scripts/dt-upload-sbom.sh boils down to this multipart POST:
http --ignore-stdin -f POST "http://localhost:8089/api/v1/bom" \
    "X-Api-Key:${DT_API_KEY}" \
    projectName=lab-5-app \
    projectVersion=0.0.1-SNAPSHOT \
    autoCreate=true \
    bom@application.cdx.json
# { "token": "a859c677-00e9-44f7-926c-913dd4b02475" }
```

`autoCreate=true` + an API key with `PROJECT_CREATION_UPLOAD` means **you never log into the UI to create projects** — the first upload makes them.

---

## What lands in Dependency Track

```bash
# The API key minted during bootstrap also reads — no basic-auth on the API in 4.14+.
http --print=b GET 'http://localhost:8089/api/v1/project' \
    "X-Api-Key:${DT_API_KEY}" \
  | jq '[.[] | {name, components: .metrics.components}]'

[
  { "name": "lab-5-app",                              "components":  56 },
  { "name": "lab-5-buildpack-cnb-lifecycle",          "components":  11 },
  { "name": "lab-5-buildpack-paketo-executable-jar",  "components": 103 }
]
```

**170 distinct components**, three projects, one continuously-scanned inventory.

DT polls the NVD on a schedule and back-fills CVEs as they're published. Tomorrow's CVE is today's email.

---

## What this gets you that Trivy doesn't

| Need | Trivy (Lab 4) | Dependency Track (Lab 8) |
|---|---|---|
| Spot check one SBOM | ✓ | ✓ |
| Continuous scanning as CVEs publish | ✗ (one-shot) | ✓ |
| Web UI for the whole fleet | ✗ | ✓ |
| Compare two SBOMs over time | ✗ | ✓ (versions on the same project) |
| Webhook on new vulnerability | ✗ | ✓ |
| CI gating on policy violations | ✓ | ✓ |

Trivy is the scalpel. Dependency Track is the **inventory**.

Notes:
- This is where the story closes. Two SBOMs (app + platform), one place that watches them both.
- If time permits, demo a deliberately-old SBOM (e.g. a Boot 3.2 application.cdx.json from a prior project) so DT shows actual CVEs.
