package in.servia.app.common;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.time.Instant;
import java.util.Map;

@RestController
@RequestMapping("/api/meta")
public class ApiController {

    @GetMapping
    public Map<String, Object> meta() {
        return Map.of(
                "application", "Servia Home Services Platform",
                "version", "1.0.0",
                "paymentMode", "DEMO_ONLY",
                "docsUrl", "/swagger-ui.html",
                "time", Instant.now().toString()
        );
    }
}
