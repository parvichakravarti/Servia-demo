package in.servia.app.chat.entity;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "chat_conversations")
public class ChatConversationEntity {
    @Id
    @Column(length = 36)
    private String id;

    @Column(name = "booking_id", nullable = false, unique = true, length = 36)
    private String bookingId;

    @Column(name = "customer_user_id", nullable = false, length = 36)
    private String customerUserId;

    @Column(name = "provider_user_id", nullable = false, length = 36)
    private String providerUserId;

    @Column(name = "masked_customer_phone", nullable = false, length = 24)
    private String maskedCustomerPhone;

    @Column(name = "masked_provider_phone", nullable = false, length = 24)
    private String maskedProviderPhone;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt = Instant.now();

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getBookingId() { return bookingId; }
    public void setBookingId(String bookingId) { this.bookingId = bookingId; }
    public String getCustomerUserId() { return customerUserId; }
    public void setCustomerUserId(String customerUserId) { this.customerUserId = customerUserId; }
    public String getProviderUserId() { return providerUserId; }
    public void setProviderUserId(String providerUserId) { this.providerUserId = providerUserId; }
    public String getMaskedCustomerPhone() { return maskedCustomerPhone; }
    public void setMaskedCustomerPhone(String maskedCustomerPhone) { this.maskedCustomerPhone = maskedCustomerPhone; }
    public String getMaskedProviderPhone() { return maskedProviderPhone; }
    public void setMaskedProviderPhone(String maskedProviderPhone) { this.maskedProviderPhone = maskedProviderPhone; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
}
