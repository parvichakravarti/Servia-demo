package in.servia.app.audit.repository;

import in.servia.app.audit.entity.FraudFlagEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface FraudFlagRepository extends JpaRepository<FraudFlagEntity, String> {
    List<FraudFlagEntity> findAllByOrderByCreatedAtDesc();
}
