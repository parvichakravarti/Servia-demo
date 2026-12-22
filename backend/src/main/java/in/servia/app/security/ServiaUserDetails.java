package in.servia.app.security;

import in.servia.app.user.entity.UserEntity;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.userdetails.UserDetails;

import java.util.Collection;
import java.util.List;

public class ServiaUserDetails implements UserDetails {

    private final UserEntity user;

    public ServiaUserDetails(UserEntity user) {
        this.user = user;
    }

    public String getUserId() {
        return user.getId();
    }

    public UserEntity getUser() {
        return user;
    }

    public String getPrimaryRole() {
        return user.getRoles().stream()
                .map(r -> r.getName().replace("ROLE_", ""))
                .findFirst()
                .orElse("CUSTOMER");
    }

    @Override
    public Collection<? extends GrantedAuthority> getAuthorities() {
        List<SimpleGrantedAuthority> auths = user.getRoles().stream()
                .map(r -> new SimpleGrantedAuthority(r.getName()))
                .toList();
        return auths;
    }

    @Override
    public String getPassword() {
        return user.getPasswordHash();
    }

    @Override
    public String getUsername() {
        return user.getUsername();
    }

    @Override
    public boolean isAccountNonLocked() {
        return !"BLOCKED".equalsIgnoreCase(user.getAccountStatus());
    }

    @Override
    public boolean isEnabled() {
        return !"BLOCKED".equalsIgnoreCase(user.getAccountStatus())
                && !"SUSPENDED".equalsIgnoreCase(user.getAccountStatus());
    }
}
