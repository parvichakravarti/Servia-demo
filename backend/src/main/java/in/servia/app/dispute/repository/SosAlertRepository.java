package in.servia.app.dispute.repository;

import in.servia.app.dispute.entity.SosAlertEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface SosAlertRepository extends JpaRepository<SosAlertEntity, String> {
    List<SosAlertEntity> findAllByOrderByCreatedAtDesc();
}
