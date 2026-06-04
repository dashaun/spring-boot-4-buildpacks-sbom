package dev.dashaun.sbom;

import tools.jackson.databind.ObjectMapper;
import tools.jackson.databind.json.JsonMapper;
import org.springframework.boot.actuate.info.Info;
import org.springframework.boot.actuate.info.InfoContributor;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.attribute.BasicFileAttributes;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.stream.Stream;

@Component
@ConfigurationProperties(prefix = "buildpack.sbom")
class BuildpackSbomInfoContributor implements InfoContributor {

    private static final ObjectMapper MAPPER = JsonMapper.builder().build();

    // Default scan roots cover both Paketo CNB v3 (/layers/sbom/launch) and the
    // classic v2 Java buildpack (/home/vcap/...). Overridden in application.properties.
    private List<String> scanRoots = List.of(
            "/layers/sbom/launch",
            "/layers/sbom/build",
            "/home/vcap/deps",
            "/home/vcap/sbom",
            "/home/vcap/app/META-INF/sbom",
            "/sbom");

    private int maxFiles = 64;

    // When true, embed parsed SBOM JSON content. When false, only emit metadata
    // (path, size, format) so /info stays small enough to skim in a terminal.
    private boolean embedContent = false;

    @Override
    public void contribute(Info.Builder builder) {
        var lineage = detectLineage();
        var files = new ArrayList<Map<String, Object>>();

        for (var root : scanRoots) {
            var rootPath = Path.of(root);
            if (!Files.isDirectory(rootPath)) continue;
            try (Stream<Path> walk = Files.walk(rootPath)) {
                walk.filter(Files::isRegularFile)
                    .filter(BuildpackSbomInfoContributor::looksLikeSbom)
                    .sorted(Comparator.comparing(Path::toString))
                    .limit(maxFiles - (long) files.size())
                    .forEach(p -> files.add(describe(p, rootPath, embedContent)));
            } catch (IOException ignored) {
                // Quietly skip unreadable roots — typical inside the runtime container.
            }
            if (files.size() >= maxFiles) break;
        }

        var payload = new LinkedHashMap<String, Object>();
        payload.put("lineage", lineage);
        payload.put("scanRoots", scanRoots);
        payload.put("found", files.size());
        payload.put("embedContent", embedContent);
        payload.put("files", files);
        builder.withDetail("buildpackSbom", payload);
    }

    // Best-effort detection: which family of buildpacks staged this container?
    //  - v3 CNB (Paketo / Tanzu Buildpacks): /layers and/or /cnb exist.
    //  - v2 classic (java_buildpack_offline): /home/vcap is the app root.
    //  - both: CNB image pushed via `cf push --docker-image` (v3 image, v2 wrapping).
    //  - unknown: neither marker present (e.g. running on a laptop).
    private static String detectLineage() {
        var v3 = Files.isDirectory(Path.of("/cnb")) || Files.isDirectory(Path.of("/layers"));
        var v2 = Files.isDirectory(Path.of("/home/vcap"));
        if (v3 && v2) return "v3-cnb-on-cf";
        if (v3)      return "v3-cnb";
        if (v2)      return "v2-classic";
        return "unknown";
    }

    private static boolean looksLikeSbom(Path p) {
        var name = p.getFileName().toString().toLowerCase();
        return name.endsWith(".cdx.json")
            || name.endsWith(".spdx.json")
            || name.endsWith(".syft.json")
            || name.equals("sbom.json")
            || name.equals("bom.json");
    }

    private static Map<String, Object> describe(Path file, Path root, boolean embedContent) {
        var entry = new LinkedHashMap<String, Object>();
        entry.put("path", file.toString());
        entry.put("format", classifyFormat(file.getFileName().toString()));
        entry.put("relativeTo", root.toString());

        // Synthetic buildpack id: segment directly under the scan root.
        // Paketo lays things out as /layers/sbom/launch/<buildpack-id>/<layer>/sbom.cdx.json.
        var rel = root.relativize(file);
        if (rel.getNameCount() > 0) {
            entry.put("buildpackId", rel.getName(0).toString());
        }

        try {
            var attrs = Files.readAttributes(file, BasicFileAttributes.class);
            entry.put("size", attrs.size());
        } catch (IOException e) {
            entry.put("size", -1);
        }

        // For CycloneDX, surface a tiny summary regardless of embedContent.
        if (file.getFileName().toString().toLowerCase().endsWith(".cdx.json")) {
            try {
                var parsed = MAPPER.readValue(file.toFile(), Map.class);
                var summary = new LinkedHashMap<String, Object>();
                summary.put("bomFormat", parsed.get("bomFormat"));
                summary.put("specVersion", parsed.get("specVersion"));
                if (parsed.get("components") instanceof List<?> components) {
                    summary.put("componentCount", components.size());
                }
                entry.put("cyclonedx", summary);
                if (embedContent) {
                    entry.put("content", parsed);
                }
            } catch (RuntimeException ignored) {
                // Malformed or unreadable — skip the summary, keep the listing.
            }
        } else if (embedContent) {
            try {
                entry.put("content", MAPPER.readValue(file.toFile(), Object.class));
            } catch (RuntimeException ignored) {
            }
        }
        return entry;
    }

    private static String classifyFormat(String filename) {
        var lower = filename.toLowerCase();
        if (lower.endsWith(".cdx.json"))  return "CycloneDX";
        if (lower.endsWith(".spdx.json")) return "SPDX";
        if (lower.endsWith(".syft.json")) return "Syft";
        return "unknown";
    }

    public List<String> getScanRoots() { return scanRoots; }
    public void setScanRoots(List<String> scanRoots) { this.scanRoots = scanRoots; }
    public int getMaxFiles() { return maxFiles; }
    public void setMaxFiles(int maxFiles) { this.maxFiles = maxFiles; }
    public boolean isEmbedContent() { return embedContent; }
    public void setEmbedContent(boolean embedContent) { this.embedContent = embedContent; }
}
