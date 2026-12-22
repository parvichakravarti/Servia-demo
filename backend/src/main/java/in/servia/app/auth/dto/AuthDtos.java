package in.servia.app.auth.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import java.util.List;

public final class AuthDtos {

    private AuthDtos() {}

    public record CustomerRegisterRequest(
            @NotBlank @Size(min = 2, max = 120) String fullName,
            @NotBlank @Size(min = 3, max = 64) String username,
            @NotBlank @Pattern(regexp = "^[0-9]{10}$", message = "Phone must contain 10 digits") String phone,
            @NotBlank @Size(min = 6, max = 100) String password,
            String email,
            String city,
            String referralCode
    ) {}

    public record ProviderRegisterRequest(
            @NotBlank @Size(min = 2, max = 120) String fullName,
            @NotBlank @Size(min = 3, max = 64) String username,
            @NotBlank @Pattern(regexp = "^[0-9]{10}$", message = "Phone must contain 10 digits") String phone,
            @NotBlank @Size(min = 6, max = 100) String password,
            @NotBlank @Size(min = 2, max = 160) String businessName,
            String bio,
            Integer experienceYears,
            String city,
            String serviceArea,
            List<String> categoryIds
    ) {}

    public record LoginRequest(
            @NotBlank String username,
            @NotBlank String password
    ) {}

    public record DemoLoginRequest(
            String role,
            String phone
    ) {}

    public record RefreshRequest(
            @NotBlank String refreshToken
    ) {}

    public record ChangePasswordRequest(
            @NotBlank String currentPassword,
            @NotBlank @Size(min = 6, max = 100) String newPassword
    ) {}

    public record UpdateProfileRequest(
            @NotBlank @Size(min = 2, max = 120) String fullName,
            String email,
            String city,
            String preferredLanguage,
            String avatarUrl,
            String emergencyContactPhone
    ) {}
}
