<!-- .slide: data-background-color="#6db33f" -->

# Closing the Loop

### Scan the SBOM with Trivy

Notes:
**~8 min** — the payoff. Lab-4 must still be running on port 9084.

```bash
# One-shot via the helper:
./scripts/scan-with-trivy.sh

# Or the manual roundtrip (Trivy 0.70+ wants a path, not stdin):
TMP=$(mktemp -t sbom.XXXXXX).cdx.json
http --check-status --print=b -a admin:changeme GET \
  localhost:9084/actuator/sbom/application > "$TMP"
trivy sbom "$TMP"
```

As of Spring Boot 4.0.6 the demo SBOM lights up immediately — Tomcat 11.0.21
in particular ships several published CVEs (CVE-2026-41293 CRITICAL, plus a
handful of HIGH/LOW). If you want a quieter scan, use a recent point release
that's been fully patched.

---

## What Trivy does

[Trivy](https://trivy.dev) is an open-source vulnerability scanner. It speaks **CycloneDX** natively — feed it a CycloneDX JSON and it will tell you which dependencies have published CVEs.

> The SBOM tells you what's in the box. Trivy tells you which of those things are on fire.

---

## The roundtrip

```bash
# Pull the SBOM from the secured endpoint, hand the path to trivy.
# --print=b: body only.  --check-status: fail on 4xx/5xx.
# GET is explicit because HTTPie defaults to POST when -a is set.
TMP=$(mktemp -t sbom.XXXXXX).cdx.json
http --check-status --print=b -a admin:changeme GET \
  localhost:9084/actuator/sbom/application > "$TMP"
trivy sbom "$TMP"

# Trivy 0.69 and earlier accepted `trivy sbom -` (stdin); 0.70+ wants a path.
```

Or use the helper:

```bash
./scripts/scan-with-trivy.sh
```

---

## Why this is interesting

The SBOM is generated **at build time** but exposed **at runtime**.

This means you're scanning the **actual deployed artifact**, not whatever was on the CI runner three months ago.

Different jars, different SBOMs. Different SBOMs, different CVEs.

---

## Production-ready variations

| Need | Approach |
|---|---|
| Scheduled scans | cron + the helper script → push to Slack on findings |
| Air-gapped envs | `trivy --offline-scan` with a pre-downloaded DB |
| Centralized inventory | Push SBOM to [Dependency-Track](https://dependencytrack.org/) |
| CI gating | Run scan in CI, fail the build on `--severity CRITICAL` |

Same pattern — the SBOM endpoint is just JSON.

Notes:
- This is the payoff slide — show the live trivy output.
- Boot 4.0.6's Tomcat 11.0.21 dependency has live CVEs in the NVD as of this writing, so the live demo will land.
- Trivy 0.70+ dropped stdin (`trivy sbom -`). Use a temp file or `--input` per the helper script.
