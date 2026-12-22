package in.servia.app.payout.repository;

import in.servia.app.payout.entity.ProviderPayoutDemoEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface ProviderPayoutDemoRepository extends JpaRepository<ProviderPayoutDemoEntity, String> {
    List<ProviderPayoutDemoEntity> findByProviderIdOrderByCreatedAtDesc(String providerId);
    List<ProviderPayoutDemoEntity> findAllByOrderByCreatedAtDesc();
}
