package in.servia.app.chat.repository;

import in.servia.app.chat.entity.ChatMessageEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface ChatMessageRepository extends JpaRepository<ChatMessageEntity, String> {
    List<ChatMessageEntity> findByConversationIdOrderByCreatedAtAsc(String conversationId);
}
