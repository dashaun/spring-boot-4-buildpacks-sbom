# AGENTS.md

Build/test matrix for the labs in this repository.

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

## Code style

- Java 25, modern style: records for DTOs, `var` for local inference, pattern matching where it reads better.
- Package: `dev.dashaun.sbom` for every lab. Labs are independent units, not modules.
- Indent: 4 spaces.
- One configuration class per concern.
- **Jackson 3 imports**: `tools.jackson.databind.*` (Spring Boot 4 ships Jackson 3). Don't import `com.fasterxml.jackson.databind.*`.

## Cross-cutting tasks

- **Bump Spring Boot version**: edit `<parent><version>` in every lab's `pom.xml`. No parent pom.
- **Bump JDK**: edit `<java.version>` in each `pom.xml` AND `java-version` in `.github/workflows/verify.yml`.
- **Update slides**: `docs/lab{1..8}.md` mirror each lab. When code changes, refresh the matching markdown.

## Cloud Foundry / Tanzu Platform

- Always `cf10`, never `cf`.
- Confirm target before any push: `cf10 target` (org/space matter).
- v2 push uses **lab-5 source code** + `manifest-v2.yml` and the `java_buildpack_offline` classic buildpack.
- v3 push uses the **OCI image** built by `spring-boot:build-image` (Paketo CNB) + `manifest-v3.yml` and a Docker registry reference.

## Automation

- `scripts/preflight.sh` — local pre-talk verification (toolchain, ports, builds, smoke-test, Trivy DB warm). Extended to verify `cf10`, `docker`, `docker-compose`, `pack`.
- `scripts/ci-verify.sh` — preflight + full Trivy scan against lab-4 + jwebserver-based docs probe.
- `.github/workflows/verify.yml` — runs `ci-verify.sh` weekly + on push/PR + on-demand.
