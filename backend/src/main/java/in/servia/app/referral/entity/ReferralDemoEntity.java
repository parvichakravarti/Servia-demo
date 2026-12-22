package in.servia.app.referral.entity;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "referrals_demo")
public class ReferralDemoEntity {
    @Id
    @Column(length = 36)
    private String id;

    @Column(name = "referrer_customer_id", nullable = false, length = 36)
    private String referrerCustomerId;

    @Column(name = "referred_phone", nullable = false, length = 20)
    private String referredPhone;

    @Column(name = "referral_code", nullable = false, length = 32)
    private String referralCode;

    @Column(name = "reward_points", nullable = false)
    private int rewardPoints = 250;

    @Column(nullable = false, length = 24)
    private String status = "INVITED";

    @Column(name = "created_at", nullable = false)
    private Instant createdAt = Instant.now();

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getReferrerCustomerId() { return referrerCustomerId; }
    public void setReferrerCustomerId(String referrerCustomerId) { this.referrerCustomerId = referrerCustomerId; }
    public String getReferredPhone() { return referredPhone; }
    public void setReferredPhone(String referredPhone) { this.referredPhone = referredPhone; }
    public String getReferralCode() { return referralCode; }
    public void setReferralCode(String referralCode) { this.referralCode = referralCode; }
    public int getRewardPoints() { return rewardPoints; }
    public void setRewardPoints(int rewardPoints) { this.rewardPoints = rewardPoints; }
    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
}
