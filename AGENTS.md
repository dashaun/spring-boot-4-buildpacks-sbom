# AGENTS.md

Guidance for coding agents working in this repository.

## What this repo is

A demo-heavy presentation about **Spring Boot 4 SBOM end-to-end** — application SBOM (lab 1–4, carried over from [`spring-boot-4-sbom`](https://github.com/dashaun/spring-boot-4-sbom)) **plus** the buildpack/container SBOM (lab 5–8, new in this repo).

The pedagogical contract from the source repo is preserved: each lab is a **minimal diff** from the previous one. A reader (or attendee) learns by spotting what changed.

- `lab-1-baseline` — plain Spring Boot 4 web app (8081)
- `lab-2-sbom` — + `cyclonedx-maven-plugin` + `/actuator/sbom` (8082)
- `lab-3-mgmt-port` — + `management.server.port` (app 8083, mgmt 9083)
- `lab-4-secured` — + Spring Security: HTTP Basic, `ACTUATOR_ADMIN` role (app 8084 / mgmt 9084)
- `lab-5-buildpack-info` — + `BuildpackSbomInfoContributor` exposing the **buildpack/container** SBOM via `/actuator/info` (app 8085 / mgmt 9085). `/info` is now gated alongside `/sbom`.
- `lab-6-cf-v2` — `cf10 push` recipe for the **v2 classic buildpack** (`java_buildpack_offline`). Source-based push.
- `lab-7-cf-v3` — `./mvnw spring-boot:build-image` + `cf10 push --docker-image` for the **Paketo CNB v3** lineage.
- `lab-8-dependency-track` — Docker Compose for Dependency Track + scripts to ingest the SBOMs from labs 4 + 5.

## Toolchain

- **JDK**: 25
- **Maven**: bundled via `./mvnw` (wrapper, downloads Maven 3.9.x)
- **Spring Boot**: 4.0.6
- **Spring Security**: 7.x (transitive, lab-4 onwards)
- **CycloneDX Maven Plugin**: 2.x (lab-2 onwards)
- **Trivy**: install per [trivy.dev](https://trivy.dev/latest/getting-started/installation/).
- **HTTPie (`http`)**: `brew install httpie`. All examples use `http`, never `curl`.
- **Static server for the deck**: `jwebserver` (built into JDK 18+).
- **Docker + Docker Compose**: for `spring-boot:build-image` (lab 7) and Dependency Track (lab 8).
- **Cloud Foundry CLI**: **always `cf10`** (v10 CLI for Tanzu Platform). Both `cf` and `cf10` are on PATH; do not substitute the v8 binary.

## Per-lab commands

| Lab | Build | Run | Verify |
|---|---|---|---|
| `lab-1-baseline`        | `cd labs/lab-1-baseline && ./mvnw -DskipTests package`         | `./mvnw spring-boot:run` | `http localhost:8081/hello` |
| `lab-2-sbom`            | `cd labs/lab-2-sbom && ./mvnw -DskipTests package`             | `./mvnw spring-boot:run` | `http localhost:8082/actuator/sbom` |
| `lab-3-mgmt-port`       | `cd labs/lab-3-mgmt-port && ./mvnw -DskipTests package`        | `./mvnw spring-boot:run` | `http localhost:9083/actuator/sbom` |
| `lab-4-secured`         | `cd labs/lab-4-secured && ./mvnw -DskipTests package`          | `./mvnw spring-boot:run` | `http -a admin:changeme GET localhost:9084/actuator/sbom` |
| `lab-5-buildpack-info`  | `cd labs/lab-5-buildpack-info && ./mvnw -DskipTests package`   | `./mvnw spring-boot:run` | `http -a admin:changeme GET localhost:9085/actuator/info` |
| `lab-6-cf-v2`           | (no build — uses lab-5 sources)                                 | `./scripts/cf-push-v2.sh` | `http -a admin:changeme GET https://<route>/actuator/info` |
| `lab-7-cf-v3`           | `cd labs/lab-5-buildpack-info && ./mvnw -DskipTests spring-boot:build-image` | `./scripts/cf-push-v3.sh` | `http -a admin:changeme GET https://<route>/actuator/info` |
| `lab-8-dependency-track`| (no build)                                                      | `./scripts/dt-up.sh`     | `open http://localhost:8088` |

## Build & run

Each lab is a **standalone Maven project** (no parent aggregator). The Maven wrapper is duplicated into each lab on purpose.

```bash
cd labs/lab-N-... && ./mvnw spring-boot:run        # iterate
cd labs/lab-N-... && ./mvnw -DskipTests package    # produce jar (embeds the app SBOM)
cd labs/lab-5-buildpack-info && ./mvnw -DskipTests spring-boot:build-image
                                                   # produce a Paketo OCI image (CNB v3)
```

Slides serve from `docs/` with the JDK's built-in static server: `jwebserver -d "$(pwd)/docs" -p 8000`.

## Two lineages, one contributor

The new `BuildpackSbomInfoContributor` (`labs/lab-5-buildpack-info/src/main/java/dev/dashaun/sbom/BuildpackSbomInfoContributor.java`) walks a configurable list of filesystem roots looking for `*.cdx.json` / `*.spdx.json` / `*.syft.json`:

- **v3 CNB (Paketo)** writes to `/layers/sbom/launch/<buildpack-id>/<layer>/sbom.cdx.json`. Pushed via `cf10 push --docker-image` after `./mvnw spring-boot:build-image`.
- **v2 classic** (`java_buildpack_offline`) writes per-component data under `/home/vcap/...`. Pushed via plain `cf10 push` with source.
- **Local laptop** (no buildpack) reports `lineage: "unknown"`, `found: 0`. The contributor is silent, not noisy.

`buildpack.sbom.scan-roots` and `buildpack.sbom.embed-content` are tunable in `application.properties`.

## Cross-building the v3 image on Apple Silicon

TAS Diego cells are linux/amd64. When building on an arm64 Mac, pass:

```bash
./mvnw -DskipTests spring-boot:build-image \
    -Dspring-boot.build-image.imagePlatform=linux/amd64
```

That flag is sufficient — manifest, lifecycle launcher, and every Paketo helper
binary come out `x86-64`. **Gotcha**: pack maintains per-image volume caches
(`pack-cache-<project>-*.build` / `.launch`). When you switch the target
platform on the same image name, stale arm64 layers can leak through. If you've
been toggling, purge those volumes before the next build. `scripts/cf-push-v3.sh`
does this defensively.

## Cloud Foundry / Tanzu Platform

The host has both `cf` (v8) and `cf10` (v10). **Use `cf10` everywhere** — the v10 CLI is what Tanzu Platform requires. Don't substitute `cf`; the manifest format and `--docker-image` ergonomics differ.

- Confirm target before any push: `cf10 target` (org/space matter).
- v2 push uses **lab-5 source code** + `manifest-v2.yml` and the `java_buildpack_offline` classic buildpack.
- v3 push uses the **OCI image** built by `spring-boot:build-image` (Paketo CNB) + `manifest-v3.yml` and a Docker registry reference.

## Architectural decisions worth preserving

- **No parent pom.** Each lab is self-contained; a reader can grok one without the others. Don't introduce an aggregator.
- **Duplicated `HelloController` across labs.** The duplication is the lesson — labs must be diff-able. Don't refactor.
- **All labs share package `dev.dashaun.sbom`** — not `lab1`/`lab2` sub-packages.
- **`changeme` is the intentional default password.** The slides call it out. Don't substitute a "more secure" placeholder.
- **`docs/reveal.js/` is vendored** (~5.5 MB), not a submodule, so the deck works offline.
- **`/actuator/info` is gated in lab-5** because it now carries the buildpack SBOM. Only `/health` stays public.

## Spring Boot 4 gotcha: Jackson 3 package

Spring Boot 4 ships Jackson 3 at `tools.jackson.databind` (not `com.fasterxml.jackson.databind`). The contributor uses the new package; IDE auto-import will offer the old one because `jackson-annotations 2.x` is also on the classpath transitively. Match the existing import.

## Spring Boot 4 gotcha: `EndpointRequest` moved

In Spring Boot 3.x, `EndpointRequest` lived at:
```
org.springframework.boot.actuate.autoconfigure.security.servlet.EndpointRequest
```
In Spring Boot 4.x, it's at:
```
org.springframework.boot.security.autoconfigure.actuate.web.servlet.EndpointRequest
```
It now ships in the `spring-boot-security` jar (pulled in by `spring-boot-starter-security`). IDE auto-import will sometimes offer the wrong one. Match the existing files.

## Code style

- Java 25, modern style: records for DTOs, `var` for local inference, pattern matching where it reads better.
- Package: `dev.dashaun.sbom` for every lab. Labs are independent units, not modules.
- Indent: 4 spaces.
- One configuration class per concern.

## Cross-cutting edits

- **Bump Spring Boot version** → edit `<parent><version>` in all `pom.xml`s.
- **Bump JDK** → edit `<java.version>` in all `pom.xml`s **and** `java-version` in `.github/workflows/verify.yml`.
- **Change a lab's behavior** → also refresh the matching `docs/labN.md`. The slides mirror the code.

## Tooling conventions

- **HTTP client**: always `http` (HTTPie), never `curl`. Always pass an explicit `GET` when using `-a`, because HTTPie 3.x defaults to POST once auth is set.
- **Static server for the deck**: always `jwebserver`, never `python -m http.server`.
- **CF CLI**: always `cf10`.

## Helper scripts

Helper scripts live under `scripts/`:
- `run-all-labs.sh`, `stop-all-labs.sh`, `scan-with-trivy.sh` (carried over).
- `cf-push-v2.sh`, `cf-push-v3.sh`, `fetch-buildpack-sbom.sh` (new).
- `dt-up.sh`, `dt-down.sh`, `dt-upload-sbom.sh` (new — Dependency Track).

## Automation

- `scripts/preflight.sh` — local pre-talk verification (toolchain, ports, builds, smoke-test, Trivy DB warm). Extended to verify `cf10`, `docker`, `docker-compose`, `pack`.
- `scripts/ci-verify.sh` — preflight + full Trivy scan against lab-4 + jwebserver-based docs probe.
- `.github/workflows/verify.yml` — runs `ci-verify.sh` weekly + on push/PR + on-demand.

## Companion files

- `README.md` — user-facing overview
- `CLAUDE.md` — pointer to this file
- Presenter cheatsheet lives in the **speaker notes of the deck itself** (Reveal.js `S` key).
