package in.servia.app.catalog.service.repository;

import in.servia.app.catalog.service.entity.PricingRuleEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface PricingRuleRepository extends JpaRepository<PricingRuleEntity, String> {
    List<PricingRuleEntity> findByActiveTrue();
}
