package in.servia.app.membership.entity;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "amc_subscriptions")
public class AmcSubscriptionEntity {
    @Id
    @Column(length = 36)
    private String id;

    @Column(name = "plan_id", nullable = false, length = 36)
    private String planId;

    @Column(name = "customer_id", nullable = false, length = 36)
    private String customerId;

    @Column(nullable = false, length = 24)
    private String status = "ACTIVE";

    @Column(name = "visits_remaining", nullable = false)
    private int visitsRemaining = 4;

    @Column(name = "started_at", nullable = false)
    private Instant startedAt = Instant.now();

    @Column(name = "expires_at", nullable = false)
    private Instant expiresAt;

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getPlanId() { return planId; }
    public void setPlanId(String planId) { this.planId = planId; }
    public String getCustomerId() { return customerId; }
    public void setCustomerId(String customerId) { this.customerId = customerId; }
    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
    public int getVisitsRemaining() { return visitsRemaining; }
    public void setVisitsRemaining(int visitsRemaining) { this.visitsRemaining = visitsRemaining; }
    public Instant getStartedAt() { return startedAt; }
    public void setStartedAt(Instant startedAt) { this.startedAt = startedAt; }
    public Instant getExpiresAt() { return expiresAt; }
    public void setExpiresAt(Instant expiresAt) { this.expiresAt = expiresAt; }
}
