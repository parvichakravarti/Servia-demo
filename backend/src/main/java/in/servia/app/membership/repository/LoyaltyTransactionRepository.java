package in.servia.app.membership.repository;

import in.servia.app.membership.entity.LoyaltyTransactionEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface LoyaltyTransactionRepository extends JpaRepository<LoyaltyTransactionEntity, String> {
    List<LoyaltyTransactionEntity> findByCustomerIdOrderByCreatedAtDesc(String customerId);
}
