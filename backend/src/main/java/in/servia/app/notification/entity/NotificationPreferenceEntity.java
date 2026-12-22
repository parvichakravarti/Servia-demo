package in.servia.app.notification.entity;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "notification_preferences")
public class NotificationPreferenceEntity {
    @Id
    @Column(name = "user_id", length = 36)
    private String userId;

    @Column(name = "booking_updates", nullable = false)
    private boolean bookingUpdates = true;

    @Column(nullable = false)
    private boolean promotions = true;

    @Column(nullable = false)
    private boolean reminders = true;

    @Column(name = "chat_messages", nullable = false)
    private boolean chatMessages = true;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt = Instant.now();

    public String getUserId() { return userId; }
    public void setUserId(String userId) { this.userId = userId; }
    public boolean isBookingUpdates() { return bookingUpdates; }
    public void setBookingUpdates(boolean bookingUpdates) { this.bookingUpdates = bookingUpdates; }
    public boolean isPromotions() { return promotions; }
    public void setPromotions(boolean promotions) { this.promotions = promotions; }
    public boolean isReminders() { return reminders; }
    public void setReminders(boolean reminders) { this.reminders = reminders; }
    public boolean isChatMessages() { return chatMessages; }
    public void setChatMessages(boolean chatMessages) { this.chatMessages = chatMessages; }
    public Instant getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(Instant updatedAt) { this.updatedAt = updatedAt; }
}
