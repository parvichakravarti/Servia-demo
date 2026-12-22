package in.servia.app.security;

import in.servia.app.user.entity.UserEntity;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;

public final class SecurityUtils {

    private SecurityUtils() {}

    public static ServiaUserDetails currentPrincipal() {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        if (auth == null || !(auth.getPrincipal() instanceof ServiaUserDetails details)) {
            throw new AccessDeniedException("Authentication required");
        }
        return details;
    }

    public static UserEntity currentUser() {
        return currentPrincipal().getUser();
    }

    public static String currentUserId() {
        return currentPrincipal().getUserId();
    }

    public static String currentRole() {
        return currentPrincipal().getPrimaryRole();
    }

    public static boolean hasRole(String roleName) {
        String target = roleName.startsWith("ROLE_") ? roleName : "ROLE_" + roleName;
        return currentPrincipal().getAuthorities().stream()
                .anyMatch(a -> a.getAuthority().equalsIgnoreCase(target));
    }
}
