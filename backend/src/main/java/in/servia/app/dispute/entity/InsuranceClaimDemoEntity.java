package in.servia.app.dispute.entity;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.Instant;

@Entity
@Table(name = "insurance_claims_demo")
public class InsuranceClaimDemoEntity {
    @Id
    @Column(length = 36)
    private String id;

    @Column(name = "booking_id", nullable = false, length = 36)
    private String bookingId;

    @Column(name = "customer_id", nullable = false, length = 36)
    private String customerId;

    @Column(name = "claim_number", nullable = false, unique = true, length = 32)
    private String claimNumber;

    @Column(name = "incident_summary", nullable = false, columnDefinition = "TEXT")
    private String incidentSummary;

    @Column(name = "claim_amount_demo", nullable = false, precision = 12, scale = 2)
    private BigDecimal claimAmountDemo;

    @Column(nullable = false, length = 24)
    private String status = "SUBMITTED";

    @Column(name = "created_at", nullable = false)
    private Instant createdAt = Instant.now();

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getBookingId() { return bookingId; }
    public void setBookingId(String bookingId) { this.bookingId = bookingId; }
    public String getCustomerId() { return customerId; }
    public void setCustomerId(String customerId) { this.customerId = customerId; }
    public String getClaimNumber() { return claimNumber; }
    public void setClaimNumber(String claimNumber) { this.claimNumber = claimNumber; }
    public String getIncidentSummary() { return incidentSummary; }
    public void setIncidentSummary(String incidentSummary) { this.incidentSummary = incidentSummary; }
    public BigDecimal getClaimAmountDemo() { return claimAmountDemo; }
    public void setClaimAmountDemo(BigDecimal claimAmountDemo) { this.claimAmountDemo = claimAmountDemo; }
    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
}
