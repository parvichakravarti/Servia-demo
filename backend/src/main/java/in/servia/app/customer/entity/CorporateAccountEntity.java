package in.servia.app.customer.entity;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.Instant;

@Entity
@Table(name = "corporate_accounts")
public class CorporateAccountEntity {
    @Id
    @Column(length = 36)
    private String id;

    @Column(name = "owner_user_id", nullable = false, length = 36)
    private String ownerUserId;

    @Column(name = "company_name", nullable = false, length = 160)
    private String companyName;

    @Column(name = "gst_number_demo", length = 40)
    private String gstNumberDemo;

    @Column(nullable = false, length = 80)
    private String city;

    @Column(name = "credit_limit_demo", nullable = false, precision = 12, scale = 2)
    private BigDecimal creditLimitDemo = new BigDecimal("50000.00");

    @Column(nullable = false, length = 24)
    private String status = "ACTIVE";

    @Column(name = "created_at", nullable = false)
    private Instant createdAt = Instant.now();

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getOwnerUserId() { return ownerUserId; }
    public void setOwnerUserId(String ownerUserId) { this.ownerUserId = ownerUserId; }
    public String getCompanyName() { return companyName; }
    public void setCompanyName(String companyName) { this.companyName = companyName; }
    public String getGstNumberDemo() { return gstNumberDemo; }
    public void setGstNumberDemo(String gstNumberDemo) { this.gstNumberDemo = gstNumberDemo; }
    public String getCity() { return city; }
    public void setCity(String city) { this.city = city; }
    public BigDecimal getCreditLimitDemo() { return creditLimitDemo; }
    public void setCreditLimitDemo(BigDecimal creditLimitDemo) { this.creditLimitDemo = creditLimitDemo; }
    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
}
