<!-- .slide: data-background-color="#191e1e" -->

# Lab 5

### Buildpack SBOM via InfoContributor

`labs/lab-5-buildpack-info/` — app `8085`, mgmt `9085`

Notes:
**~10 min** — this is the conceptual heart of the new material. The lab itself is a small diff from Lab 4 (one new class, one property block) but the *idea* is large: the platform was always writing SBOMs alongside yours; nobody just looks at them.

```bash
cd labs/lab-5-buildpack-info && ./mvnw spring-boot:run

# Locally there are no buildpack SBOMs to find — that's the "before" picture:
http --print=b -a admin:changeme GET localhost:9085/actuator/info | jq '.buildpackSbom'
# {"lineage":"unknown","found":0,"files":[]}
```

The "after" pictures come in Lab 6 (v2) and Lab 7 (v3).

---

## The diff from Lab 4

**One new component. No new dependencies.**

```text
labs/lab-5-buildpack-info/src/main/java/dev/dashaun/sbom/
├── ActuatorSecurityConfig.java       # /info also gated now
├── BuildpackSbomInfoContributor.java # ← new
├── HelloController.java
└── Lab5Application.java
```

---

## The InfoContributor

```java
@Component
@ConfigurationProperties(prefix = "buildpack.sbom")
class BuildpackSbomInfoContributor implements InfoContributor {

    private List<String> scanRoots = List.of(
        "/layers/sbom/launch",          // v3 (Paketo CNB)
        "/layers/sbom/build",
        "/home/vcap/deps",              // v2 (classic)
        "/home/vcap/sbom",
        "/home/vcap/app/META-INF/sbom",
        "/sbom");

    @Override public void contribute(Info.Builder builder) {
        var lineage = detectLineage();
        var files = scanRoots.stream()
            .flatMap(BuildpackSbomInfoContributor::walkForSboms)
            .toList();
        builder.withDetail("buildpackSbom", Map.of(
            "lineage", lineage, "found", files.size(), "files", files));
    }
}
```

(see the repo for the unabridged version with format detection and CycloneDX summarisation)

---

## Lineage detection

```java
private static String detectLineage() {
    var v3 = Files.isDirectory(Path.of("/cnb"))
          || Files.isDirectory(Path.of("/layers"));
    var v2 = Files.isDirectory(Path.of("/home/vcap"));
    if (v3 && v2) return "v3-cnb-on-cf";   // CNB image cf-pushed
    if (v3)      return "v3-cnb";          // Paketo CNB
    if (v2)      return "v2-classic";      // Classic CF/Tanzu
    return "unknown";                       // Laptop
}
```

Two filesystem markers, three labels. Cheap, reliable, no `VCAP_*` parsing.

---

## Gate `/info` too

```java
// Lab 4:                    // Lab 5:
.requestMatchers(EndpointRequest    .requestMatchers(EndpointRequest
    .to("health", "info"))         .to("health"))
    .permitAll()                       .permitAll()
.anyRequest().hasRole(             .anyRequest().hasRole(
    "ACTUATOR_ADMIN")                  "ACTUATOR_ADMIN")
```

`/info` now carries the buildpack SBOM. **Only `/health` stays public** — that's the one your load balancer needs.

---

## Spring Boot 4 gotcha: Jackson 3

```java
// Spring Boot 3 / Jackson 2 (the import IDEs auto-offer):
import com.fasterxml.jackson.databind.ObjectMapper;

// Spring Boot 4 / Jackson 3:
import tools.jackson.databind.ObjectMapper;
import tools.jackson.databind.json.JsonMapper;

private static final ObjectMapper MAPPER = JsonMapper.builder().build();
```

`com.fasterxml.jackson.annotations:2.x` is *still* on the classpath transitively, which is why the IDE proposes the wrong one.

---

## Run it locally

```bash
cd labs/lab-5-buildpack-info && ./mvnw spring-boot:run
```

```bash
http -h -a admin:changeme GET localhost:9085/actuator/info | head -n1
# HTTP/1.1 200

http --print=b -a admin:changeme GET \
    localhost:9085/actuator/info | jq '.buildpackSbom'
# {
#   "lineage": "unknown",
#   "scanRoots": [...],
#   "found": 0,
#   "files": []
# }
```

`lineage:"unknown"` is the right answer **on a laptop**. The contributor stays quiet when there's no buildpack underneath.

---

## So what changes when we deploy?

The same code, the same `/actuator/info` endpoint, running on Tanzu Platform with two different buildpacks:

| Push command | Lineage | Files found |
|---|---|---|
| `cf push` (default classic buildpack) | `v2-classic` | **1** |
| `cf push --docker-image` (Paketo CNB) | `v3-cnb` | **10** |

That's Labs 6 and 7.

Notes:
- Stay on this lab a beat — the **interesting** thing isn't the code, it's the fact that the platform was already writing these SBOMs and we just weren't looking.
- Don't show the source for `BuildpackSbomInfoContributor` line by line. Show it as a silhouette, then jump to the demo.
