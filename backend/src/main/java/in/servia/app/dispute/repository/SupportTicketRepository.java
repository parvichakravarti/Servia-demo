package in.servia.app.dispute.repository;

import in.servia.app.dispute.entity.SupportTicketEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface SupportTicketRepository extends JpaRepository<SupportTicketEntity, String> {
    List<SupportTicketEntity> findByUserIdOrderByCreatedAtDesc(String userId);
    List<SupportTicketEntity> findAllByOrderByCreatedAtDesc();
}
