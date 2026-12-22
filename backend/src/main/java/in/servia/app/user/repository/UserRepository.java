package in.servia.app.user.repository;

import in.servia.app.user.entity.UserEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface UserRepository extends JpaRepository<UserEntity, String> {
    Optional<UserEntity> findByUsernameIgnoreCase(String username);
    Optional<UserEntity> findByPhone(String phone);
    boolean existsByUsernameIgnoreCase(String username);
    boolean existsByPhone(String phone);
    List<UserEntity> findByAccountStatus(String accountStatus);
}
