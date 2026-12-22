package in.servia.app.commission.repository;

import in.servia.app.commission.entity.ProviderEarningDemoEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;

public interface ProviderEarningDemoRepository extends JpaRepository<ProviderEarningDemoEntity, String> {
    List<ProviderEarningDemoEntity> findByProviderIdOrderByCreatedAtDesc(String providerId);
    Optional<ProviderEarningDemoEntity> findByBookingId(String bookingId);
}
