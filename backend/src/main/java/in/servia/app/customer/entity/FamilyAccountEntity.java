package in.servia.app.customer.entity;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "family_accounts")
public class FamilyAccountEntity {
    @Id
    @Column(length = 36)
    private String id;

    @Column(name = "owner_user_id", nullable = false, length = 36)
    private String ownerUserId;

    @Column(name = "family_name", nullable = false, length = 120)
    private String familyName;

    @Column(name = "member_phones_json", nullable = false, columnDefinition = "TEXT")
    private String memberPhonesJson = "[]";

    @Column(name = "created_at", nullable = false)
    private Instant createdAt = Instant.now();

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getOwnerUserId() { return ownerUserId; }
    public void setOwnerUserId(String ownerUserId) { this.ownerUserId = ownerUserId; }
    public String getFamilyName() { return familyName; }
    public void setFamilyName(String familyName) { this.familyName = familyName; }
    public String getMemberPhonesJson() { return memberPhonesJson; }
    public void setMemberPhonesJson(String memberPhonesJson) { this.memberPhonesJson = memberPhonesJson; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
}
