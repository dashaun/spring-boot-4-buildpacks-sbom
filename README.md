# Spring Boot 4 — App + Buildpack SBOMs, end to end

A demo-heavy presentation repo. Picks up where [`spring-boot-4-sbom`](https://github.com/dashaun/spring-boot-4-sbom) left off and extends the story to the **buildpack/container SBOM**: the one your platform's buildpack produces when it stages your app.

The path:

1. **Labs 1–4 (carry over):** build, expose, isolate, and secure the application SBOM with Spring Boot 4 + the CycloneDX Maven plugin.
2. **Lab 5 (new):** a custom `InfoContributor` discovers buildpack/container SBOMs at runtime and exposes them via `/actuator/info`.
3. **Lab 6 (new):** `cf push` to Tanzu Platform with the **v2 classic buildpack** (`java_buildpack_offline`).
4. **Lab 7 (new):** `./mvnw spring-boot:build-image` → push the OCI image with `cf push --docker-image`. **CNB v3 (Paketo Buildpacks).**
5. **Lab 8 (new):** stand up [Dependency Track](https://dependencytrack.org/) via Docker Compose; upload the application SBOM and the buildpack/container SBOMs into it.

> Companion presentation lives in [`docs/`](./docs/) (Reveal.js, served from any static host).

## Quick start

```bash
# JDK 25 + a recent Maven (the wrapper takes care of Maven)
git clone https://github.com/dashaun/spring-boot-4-buildpacks-sbom
cd spring-boot-4-buildpacks-sbom

cd labs/lab-5-buildpack-info && ./mvnw spring-boot:run
```

## The labs

| Lab | What it adds | App | Mgmt |
|---|---|---|---|
| [lab-1-baseline](./labs/lab-1-baseline)             | Plain Spring Boot 4 + actuator                                           | 8081 | — |
| [lab-2-sbom](./labs/lab-2-sbom)                     | + CycloneDX plugin, `/actuator/sbom`                                     | 8082 | 8082 |
| [lab-3-mgmt-port](./labs/lab-3-mgmt-port)           | + dedicated management port                                              | 8083 | 9083 |
| [lab-4-secured](./labs/lab-4-secured)               | + Spring Security HTTP Basic + `ACTUATOR_ADMIN` role                     | 8084 | 9084 |
| [lab-5-buildpack-info](./labs/lab-5-buildpack-info) | + `BuildpackSbomInfoContributor` (CNB v3 + classic v2)                   | 8085 | 9085 |
| [lab-6-cf-v2](./labs/lab-6-cf-v2)                   | `cf10 push` to Tanzu Platform (v2 buildpack, app source)                 | route | route |
| [lab-7-cf-v3](./labs/lab-7-cf-v3)                   | `spring-boot:build-image` → `cf10 push --docker-image` (Paketo CNB)      | route | route |
| [lab-8-dependency-track](./labs/lab-8-dependency-track) | Docker Compose for Dependency Track + upload scripts                  | 8088 | — |

Labs 6 and 7 are **deployment recipes** (manifests + scripts) for the lab-5 app. Lab 8 is the **analysis sink** that consumes every SBOM the earlier labs produced.

## The demo arc

1. **Build it** — `cyclonedx-maven-plugin` embeds an SBOM in the jar (lab 2 onwards).
2. **Expose it** — `/actuator/sbom` lists embedded SBOMs.
3. **Isolate it** — lab 3 moves the actuator to its own port.
4. **Secure it** — lab 4 gates `/actuator/sbom` behind HTTP Basic + a role.
5. **Discover the *other* SBOM** — lab 5's `InfoContributor` finds the SBOMs that the **buildpack** wrote when it staged the app, and exposes them via `/actuator/info`.
6. **Prove it on a real platform** — labs 6 and 7 deploy to Tanzu Platform with both buildpack lineages (v2 and v3 / Paketo CNB).
7. **Centralise it** — lab 8 ingests every SBOM into Dependency Track for continuous CVE analysis.

```bash
# Lab 5 — the buildpack SBOM contributor (running locally returns lineage:"unknown")
http --check-status -a admin:changeme GET \
  http://localhost:9085/actuator/info | jq '.buildpackSbom'
```

## Running the presentation

```bash
jwebserver -d "$(pwd)/docs" -p 8000
# open http://localhost:8000
```

## Presenting

Presenter cheatsheet lives in the **speaker notes of the deck itself** (press `S` in Reveal.js to open speaker view). The title slide carries pre-flight + setup; each lab's title slide carries its timing and paste-able demo commands.

## Companion docs

- [`CLAUDE.md`](./CLAUDE.md) — architecture & build commands (for AI coding assistants)
- [`AGENTS.md`](./AGENTS.md) — per-lab build/test matrix
