package in.servia.app.sync.repository;

import in.servia.app.sync.entity.SyncReceiptEntity;
import org.springframework.data.jpa.repository.JpaRepository;

public interface SyncReceiptRepository extends JpaRepository<SyncReceiptEntity, String> {
}
