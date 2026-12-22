package in.servia.app.chat.repository;

import in.servia.app.chat.entity.ChatConversationEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;

public interface ChatConversationRepository extends JpaRepository<ChatConversationEntity, String> {
    Optional<ChatConversationEntity> findByBookingId(String bookingId);
    List<ChatConversationEntity> findByCustomerUserIdOrProviderUserIdOrderByCreatedAtDesc(String customerUserId, String providerUserId);
}
