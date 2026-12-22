package in.servia.app.membership.repository;

import in.servia.app.membership.entity.AmcPlanEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface AmcPlanRepository extends JpaRepository<AmcPlanEntity, String> {
    List<AmcPlanEntity> findByActiveTrue();
}
