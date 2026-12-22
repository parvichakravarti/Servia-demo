package in.servia.app.customer.entity;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "customers")
public class CustomerEntity {

    @Id
    @Column(length = 36)
    private String id;

    @Column(name = "user_id", nullable = false, unique = true, length = 36)
    private String userId;

    @Column(name = "loyalty_tier", nullable = false, length = 32)
    private String loyaltyTier = "SILVER";

    @Column(name = "referral_code", nullable = false, unique = true, length = 32)
    private String referralCode;

    @Column(name = "referred_by_code", length = 32)
    private String referredByCode;

    @Column(name = "corporate_account_id", length = 36)
    private String corporateAccountId;

    @Column(name = "family_account_id", length = 36)
    private String familyAccountId;

    @Column(name = "emergency_contact_phone", length = 20)
    private String emergencyContactPhone;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt = Instant.now();

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt = Instant.now();

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getUserId() { return userId; }
    public void setUserId(String userId) { this.userId = userId; }
    public String getLoyaltyTier() { return loyaltyTier; }
    public void setLoyaltyTier(String loyaltyTier) { this.loyaltyTier = loyaltyTier; }
    public String getReferralCode() { return referralCode; }
    public void setReferralCode(String referralCode) { this.referralCode = referralCode; }
    public String getReferredByCode() { return referredByCode; }
    public void setReferredByCode(String referredByCode) { this.referredByCode = referredByCode; }
    public String getCorporateAccountId() { return corporateAccountId; }
    public void setCorporateAccountId(String corporateAccountId) { this.corporateAccountId = corporateAccountId; }
    public String getFamilyAccountId() { return familyAccountId; }
    public void setFamilyAccountId(String familyAccountId) { this.familyAccountId = familyAccountId; }
    public String getEmergencyContactPhone() { return emergencyContactPhone; }
    public void setEmergencyContactPhone(String emergencyContactPhone) { this.emergencyContactPhone = emergencyContactPhone; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(Instant updatedAt) { this.updatedAt = updatedAt; }
}
