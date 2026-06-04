<!-- .slide: data-background-color="#191e1e" -->

# Recap

---

## What we covered

**The application SBOM** (labs 1-4 + Trivy):

1. **Build it** — `cyclonedx-maven-plugin` embeds an SBOM in the jar.
2. **Expose it** — `/actuator/sbom` is one config line away.
3. **Isolate it** — `management.server.port` keeps it off the public listener.
4. **Secure it** — `EndpointRequest` matchers + role-based HTTP Basic.
5. **Scan it** — `trivy sbom <file>` closes the loop on supply-chain CVEs.

**The buildpack SBOM** (labs 5-8):

6. **Discover it** — `InfoContributor` walks `/layers/sbom/launch/...` and `/home/vcap/...`.
7. **Compare lineages** — v2 classic gives 1 SBOM; Paketo CNB v3 gives 10.
8. **Ship both to Dependency Track** — continuous CVE analysis for the *whole* container.

---

## Spring Boot 4 superpowers used

| Feature | Lab |
|---|---|
| `spring-boot-starter-actuator`            | 2 |
| `cyclonedx-maven-plugin` (version-managed) | 2 |
| `/actuator/sbom` endpoint (auto-config)   | 2 |
| `management.server.port`                  | 3 |
| `EndpointRequest.toAnyEndpoint()`         | 4 |
| Role-based `authorizeHttpRequests`        | 4 |
| `InfoContributor` + `/actuator/info`      | 5 |
| `spring-boot:build-image` (Paketo CNB)    | 7 |
| Jackson 3 (`tools.jackson.databind`)      | 5 |

---

## Two SBOMs, one inventory

```text
                  ┌─────────────────┐
   your code  ──▶ │ application.cdx │ ──┐
                  └─────────────────┘    │
                                         ▼
                                  ┌──────────────────┐
                                  │ Dependency Track │
                                  └──────────────────┘
                                         ▲
                  ┌─────────────────┐    │
   platform   ──▶ │ /layers/sbom/.. │ ──┘
                  └─────────────────┘
```

Same scanner, both inputs, one place to look when the next Log4Shell drops.

---

## Take it home

```bash
git clone https://github.com/dashaun/spring-boot-4-buildpacks-sbom
```

- **Eight labs**, each a `diff` from the previous one.
- **Slides + speaker notes** — `jwebserver -d "$(pwd)/docs" -p 8000`.
- **One Dependency Track**, three projects, 170 components.

---

<!-- .slide: data-background-color="#6db33f" -->

# Thank you

@dashaun on most places · dashaun.com
