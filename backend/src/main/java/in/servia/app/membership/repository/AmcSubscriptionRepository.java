package in.servia.app.membership.repository;

import in.servia.app.membership.entity.AmcSubscriptionEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface AmcSubscriptionRepository extends JpaRepository<AmcSubscriptionEntity, String> {
    List<AmcSubscriptionEntity> findByCustomerIdOrderByStartedAtDesc(String customerId);
}
