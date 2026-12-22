package in.servia.app.sync.entity;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "sync_receipts")
public class SyncReceiptEntity {
    @Id
    @Column(name = "client_event_id", length = 64)
    private String clientEventId;

    @Column(name = "user_id", nullable = false, length = 36)
    private String userId;

    @Column(name = "event_type", nullable = false, length = 80)
    private String eventType;

    @Column(nullable = false, length = 24)
    private String status;

    @Column(name = "server_entity_id", length = 64)
    private String serverEntityId;

    @Column(length = 255)
    private String message;

    @Column(name = "processed_at", nullable = false)
    private Instant processedAt = Instant.now();

    public String getClientEventId() { return clientEventId; }
    public void setClientEventId(String clientEventId) { this.clientEventId = clientEventId; }
    public String getUserId() { return userId; }
    public void setUserId(String userId) { this.userId = userId; }
    public String getEventType() { return eventType; }
    public void setEventType(String eventType) { this.eventType = eventType; }
    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
    public String getServerEntityId() { return serverEntityId; }
    public void setServerEntityId(String serverEntityId) { this.serverEntityId = serverEntityId; }
    public String getMessage() { return message; }
    public void setMessage(String message) { this.message = message; }
    public Instant getProcessedAt() { return processedAt; }
    public void setProcessedAt(Instant processedAt) { this.processedAt = processedAt; }
}
