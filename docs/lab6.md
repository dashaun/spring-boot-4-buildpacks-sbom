<!-- .slide: data-background-color="#191e1e" -->

# Lab 6

### cf push — v2 classic buildpack

`labs/lab-6-cf-v2/` — Tanzu Platform, source push

Notes:
**~5 min** — show the cf push, hit the live route, then *contrast* with what we expected to see. The interesting part is that we get an SBOM in the response despite the v2 buildpack itself not generating one.

```bash
# preflight: build the jar lab-6 will push
(cd labs/lab-5-buildpack-info && ./mvnw -DskipTests package)

# push
cf10 push -f labs/lab-6-cf-v2/manifest-v2.yml

ROUTE="lab-5-buildpack-info-v2.apps.tas-ndc.kuhn-labs.com"
http --check-status -a admin:changeme GET \
    "https://${ROUTE}/actuator/info" | jq '.buildpackSbom'
```

---

## The manifest

```yaml
applications:
  - name: lab-5-buildpack-info-v2
    memory: 1G
    buildpacks:
      - java_buildpack_offline   # ← the classic v2 buildpack
    path: ../lab-5-buildpack-info/target/lab-5-buildpack-info-0.0.1-SNAPSHOT.jar
    env:
      SPRING_PROFILES_ACTIVE: cf
      JBP_CONFIG_OPEN_JDK_JRE: '{ jre: { version: 25.+ } }'
      BUILDPACK_SBOM_SCAN_ROOTS:
        "/home/vcap/deps,/home/vcap/sbom,
         /home/vcap/app/META-INF/sbom,/sbom,/layers/sbom/launch"
      ACTUATOR_PASSWORD: changeme
```

The `application-cf.properties` profile collapses app + management onto the platform-assigned `$PORT` — CF only routes one port per app.

---

## Push it

```bash
$ cf10 push -f manifest-v2.yml
Staging app and tracing logs...
   ----->  Java Buildpack v4.90.0 (offline)
   ----->  Downloading Open Jdk JRE 25.0.2_12 (cached)
   ----->  Downloading Open JDK Like Memory Calculator
   ...
   buildpacks: java_buildpack_offline v4.90.0
   instances:  1/1   memory:  1024M
```

The classic buildpack explodes your jar onto `/home/vcap/app/`. The `META-INF/sbom/` directory the CycloneDX plugin embedded is now **a real path on the running container**.

---

## What the contributor reports

```json
{
  "lineage": "v2-classic",
  "scanRoots": [
    "/home/vcap/deps",
    "/home/vcap/sbom",
    "/home/vcap/app/META-INF/sbom",
    "/sbom",
    "/layers/sbom/launch"
  ],
  "found": 1,
  "files": [
    {
      "path": "/home/vcap/app/META-INF/sbom/application.cdx.json",
      "format": "CycloneDX",
      "size": 145529,
      "cyclonedx": {
        "bomFormat": "CycloneDX",
        "specVersion": "1.6",
        "componentCount": 56
      }
    }
  ]
}
```

---

## What this is telling us

The v2 classic Java buildpack does **not** generate an SBOM of its own — there's no `/layers/sbom/...` directory, no per-component manifest.

What we *do* find is the SBOM **you** shipped, now visible on the running container because the jar was exploded onto disk:

> "Lineage v2-classic means: trust your application SBOM and audit it carefully. The platform isn't going to tell you what JRE it linked."

That's the v2 deal. It's not nothing — it's just one SBOM.

---

## So what's missing?

- The JRE version is in `staging_info.yml`, not as a CycloneDX SBOM.
- Native libraries (security provider, certificate mapper, jvmkill agent) are listed in the buildpack log, but not in a machine-readable BOM.
- For Dependency Track / Trivy to see them, **you have to pre-author** that data.

The next lab uses a different buildpack lineage that *does* publish all of this.

Notes:
- Punchline: "Same `cf push`. Same Spring Boot. Different buildpack. **10x** more SBOMs." Save that line for after the v3 demo.
