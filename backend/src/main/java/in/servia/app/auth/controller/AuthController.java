package in.servia.app.auth.controller;

import in.servia.app.auth.dto.AuthDtos.*;
import in.servia.app.auth.service.AuthService;
import in.servia.app.security.SecurityUtils;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

@RestController
@RequestMapping("/api/auth")
public class AuthController {

    private final AuthService authService;

    public AuthController(AuthService authService) {
        this.authService = authService;
    }

    @PostMapping("/register/customer")
    public ResponseEntity<Map<String, Object>> registerCustomer(@Valid @RequestBody CustomerRegisterRequest req) {
        return ResponseEntity.ok(authService.registerCustomer(req));
    }

    @PostMapping("/register/provider")
    public ResponseEntity<Map<String, Object>> registerProvider(@Valid @RequestBody ProviderRegisterRequest req) {
        return ResponseEntity.ok(authService.registerProvider(req));
    }

    @PostMapping("/login")
    public ResponseEntity<Map<String, Object>> login(@Valid @RequestBody LoginRequest req) {
        return ResponseEntity.ok(authService.login(req));
    }

    @PostMapping("/demo-login")
    public ResponseEntity<Map<String, Object>> demoLogin(@RequestBody DemoLoginRequest req) {
        return ResponseEntity.ok(authService.demoLogin(req));
    }

    @PostMapping("/refresh")
    public ResponseEntity<Map<String, Object>> refresh(@Valid @RequestBody RefreshRequest req) {
        return ResponseEntity.ok(authService.refresh(req));
    }

    @PostMapping("/logout")
    public ResponseEntity<Map<String, Object>> logout() {
        authService.logout(SecurityUtils.currentUserId());
        return ResponseEntity.ok(Map.of("message", "Logged out successfully"));
    }

    @GetMapping("/me")
    public ResponseEntity<Map<String, Object>> me() {
        return ResponseEntity.ok(authService.profile(SecurityUtils.currentUser()));
    }

    @PutMapping("/profile")
    public ResponseEntity<Map<String, Object>> updateProfile(@Valid @RequestBody UpdateProfileRequest req) {
        return ResponseEntity.ok(authService.updateProfile(SecurityUtils.currentUserId(), req));
    }

    @PostMapping("/change-password")
    public ResponseEntity<Map<String, Object>> changePassword(@Valid @RequestBody ChangePasswordRequest req) {
        authService.changePassword(SecurityUtils.currentUserId(), req);
        return ResponseEntity.ok(Map.of("message", "Password updated successfully"));
    }
}
