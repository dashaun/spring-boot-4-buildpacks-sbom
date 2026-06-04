package dev.dashaun.sbom;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
class HelloController {

    @GetMapping("/hello")
    String hello() {
        return "Hello from lab-5-buildpack-info. " +
               "App SBOM:       /actuator/sbom/application (ACTUATOR_ADMIN). " +
               "Buildpack SBOM: /actuator/info -> buildpackSbom (ACTUATOR_ADMIN).";
    }
}
