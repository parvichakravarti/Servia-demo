package in.servia.app.audit.repository;

import in.servia.app.audit.entity.AuditLogEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface AuditLogRepository extends JpaRepository<AuditLogEntity, String> {
    List<AuditLogEntity> findTop100ByOrderByCreatedAtDesc();
}
