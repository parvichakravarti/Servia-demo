package in.servia.app.dispute.repository;

import in.servia.app.dispute.entity.InsuranceClaimDemoEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface InsuranceClaimDemoRepository extends JpaRepository<InsuranceClaimDemoEntity, String> {
    List<InsuranceClaimDemoEntity> findByCustomerIdOrderByCreatedAtDesc(String customerId);
    List<InsuranceClaimDemoEntity> findAllByOrderByCreatedAtDesc();
}
