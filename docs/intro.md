<!-- .slide: data-background-color="#6db33f" -->

# Spring Boot 4

### App + Buildpack SBOMs, end to end

DaShaun Carter | Spring Developer Advocate

Notes:
**Pre-flight (run before going on stage)**
- `./scripts/preflight.sh` — verifies toolchain, ports, builds each lab, smoke-tests every endpoint, warms the Trivy DB.
- `./scripts/dt-up.sh` — start Dependency Track in the background (~60-90 s warm-up).
- `cf10 target` — confirm you're targeted at the right TAS org/space *before* the v2/v3 deploy demos.

**Running this deck**
- `jwebserver -d "$(pwd)/docs" -p 8000` — JDK 18+ built-in static server.
- Open http://localhost:8000 in a presenter window.

**Reveal.js shortcuts**
- `S` — speaker view (notes + next slide + timer)
- `B` — black out screen
- `F` — fullscreen
- `Esc` — slide overview

**Suggested timing (~75 min + Q&A)**

| Section | Time |
|---|---|
| Intro: two SBOMs, not one | 5 min |
| Lab 1: baseline | 3 min |
| Lab 2: + CycloneDX + `/actuator/sbom` | 8 min |
| Lab 3: + separate management port | 5 min |
| Lab 4: + Spring Security | 10 min |
| Trivy demo (scan app SBOM for CVEs) | 8 min |
| Lab 5: BuildpackSbomInfoContributor | 10 min |
| Lab 6/7: cf push v2 vs v3 — *the* side-by-side | 12 min |
| Lab 8: Dependency Track ingests everything | 10 min |
| Q & A | open |

**Live-demo gotchas**
- Port still bound from a prior run → `lsof -i :PORT`, then kill.
- `./mvnw` taking forever first time → preflight already packaged all labs.
- TAS v3 cross-build on Apple Silicon → use `./scripts/cf-push-v3.sh`. It passes `-Dspring-boot.build-image.imagePlatform=linux/amd64` and purges `pack-cache-<project>-*` volumes first — stale arm64 layers can leak through if you've toggled the target platform on the same image name.
- Dependency Track first login → `admin/admin`, force-change. Generate API key in Administration → Access Management → Teams → Automation → API Keys.

**Narrative**
- The app SBOM is only half the story. The **platform** also writes SBOMs while it stages your app — for the JRE, the lifecycle, the helpers, the CA cert bundle. They live inside the running container and almost nobody looks at them.
- We're going to surface them through an `InfoContributor` that works for **both** lineages of buildpacks: the **classic v2** (what `cf push` uses by default on Tanzu Platform) and **CNB v3** (Paketo, what `spring-boot:build-image` produces).
- Then we ship both shapes to Dependency Track and let it tell us what's vulnerable.

---

## Two SBOMs, not one

When you ship a Spring Boot app to a platform, **two different parties** declare what's inside:

- **You** — the `cyclonedx-maven-plugin` writes `META-INF/sbom/application.cdx.json` into your jar.
- **The platform** — the buildpack that stages your container writes its own SBOMs for **everything else it added**: the JRE, native libraries, CA certs, the launcher.

> The app SBOM tells you what *you* shipped. The buildpack SBOM tells you what the *platform* shipped on your behalf.

Both end up running. Both can have CVEs.

---

## What you'll see

```text
Lab 1: Baseline app                       → no SBOM, just a starting point
Lab 2: + CycloneDX + /actuator/sbom       → the application SBOM
Lab 3: + dedicated management port        → blast-radius reduction
Lab 4: + Spring Security                  → who gets to see the ingredient list?
       → Pipe SBOM into Trivy             → close the loop on CVE scanning
                                          –––
Lab 5: + BuildpackSbomInfoContributor     → surface the *platform's* SBOMs
Lab 6: cf push (v2 classic buildpack)     → lineage: v2-classic
Lab 7: cf push --docker-image (CNB v3)    → lineage: v3-cnb
Lab 8: Dependency Track via docker-compose → upload everything; CVEs at a glance
```

Each lab is a `diff` away from the previous one.

---

## The repo

```bash
git clone https://github.com/dashaun/spring-boot-4-buildpacks-sbom
cd spring-boot-4-buildpacks-sbom
```

- **Each lab is standalone** — `cd labs/lab-N && ./mvnw spring-boot:run`.
- **Slides are the repo** — what you're reading is in `docs/`.
- **Tanzu Platform CLI**: always `cf10`, never `cf` (v10 is required for TAS-NDC).

Notes:
- Prerequisites: JDK 25, Docker (for Paketo + Dependency Track), HTTPie, Trivy, `cf10` already targeted at a TAS org/space.
- The new labs assume you're logged into a registry that TAS can pull from (we use `docker.io/dashaun`).
