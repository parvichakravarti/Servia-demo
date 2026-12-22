package in.servia.app.dispute.repository;

import in.servia.app.dispute.entity.SupportMessageEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface SupportMessageRepository extends JpaRepository<SupportMessageEntity, String> {
    List<SupportMessageEntity> findByTicketIdOrderByCreatedAtAsc(String ticketId);
}
