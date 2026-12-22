package in.servia.app.membership.repository;

import in.servia.app.membership.entity.LoyaltyPointEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.Optional;

public interface LoyaltyPointRepository extends JpaRepository<LoyaltyPointEntity, String> {
    Optional<LoyaltyPointEntity> findByCustomerId(String customerId);
}
