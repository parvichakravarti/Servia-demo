package in.servia.app.provider.entity;

import jakarta.persistence.*;

@Entity
@Table(name = "provider_skills")
public class ProviderSkillEntity {
    @Id
    @Column(length = 36)
    private String id;

    @Column(name = "provider_id", nullable = false, length = 36)
    private String providerId;

    @Column(name = "category_id", nullable = false, length = 36)
    private String categoryId;

    @Column(name = "skill_name", nullable = false, length = 120)
    private String skillName;

    @Column(nullable = false)
    private boolean certified = false;

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getProviderId() { return providerId; }
    public void setProviderId(String providerId) { this.providerId = providerId; }
    public String getCategoryId() { return categoryId; }
    public void setCategoryId(String categoryId) { this.categoryId = categoryId; }
    public String getSkillName() { return skillName; }
    public void setSkillName(String skillName) { this.skillName = skillName; }
    public boolean isCertified() { return certified; }
    public void setCertified(boolean certified) { this.certified = certified; }
}
