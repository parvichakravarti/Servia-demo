package in.servia.app.referral.repository;

import in.servia.app.referral.entity.ReferralDemoEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface ReferralDemoRepository extends JpaRepository<ReferralDemoEntity, String> {
    List<ReferralDemoEntity> findByReferrerCustomerIdOrderByCreatedAtDesc(String referrerCustomerId);
}
