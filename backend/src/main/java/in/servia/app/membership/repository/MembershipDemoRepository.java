package in.servia.app.membership.repository;

import in.servia.app.membership.entity.MembershipDemoEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;

public interface MembershipDemoRepository extends JpaRepository<MembershipDemoEntity, String> {
    List<MembershipDemoEntity> findByUserIdOrderByStartedAtDesc(String userId);
    Optional<MembershipDemoEntity> findFirstByUserIdAndStatusOrderByExpiresAtDesc(String userId, String status);
}
