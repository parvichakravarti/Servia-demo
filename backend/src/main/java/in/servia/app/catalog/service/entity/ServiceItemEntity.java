package in.servia.app.catalog.service.entity;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.Instant;

@Entity
@Table(name = "services")
public class ServiceItemEntity {
    @Id
    @Column(length = 36)
    private String id;

    @Column(name = "category_id", nullable = false, length = 36)
    private String categoryId;

    @Column(nullable = false, unique = true, length = 80)
    private String slug;

    @Column(nullable = false, length = 160)
    private String name;

    @Column(name = "short_description", length = 255)
    private String shortDescription;

    @Column(nullable = false, columnDefinition = "TEXT")
    private String description;

    @Column(name = "inclusions_json", nullable = false, columnDefinition = "TEXT")
    private String inclusionsJson = "[]";

    @Column(name = "exclusions_json", nullable = false, columnDefinition = "TEXT")
    private String exclusionsJson = "[]";

    @Column(name = "base_price", nullable = false, precision = 12, scale = 2)
    private BigDecimal basePrice;

    @Column(name = "duration_minutes", nullable = false)
    private int durationMinutes = 45;

    @Column(name = "warranty_days", nullable = false)
    private int warrantyDays = 30;

    @Column(name = "warranty_terms", length = 255)
    private String warrantyTerms;

    @Column(name = "image_url", length = 500)
    private String imageUrl;

    @Column(name = "rating_avg", nullable = false, precision = 3, scale = 2)
    private BigDecimal ratingAvg = new BigDecimal("4.80");

    @Column(name = "review_count", nullable = false)
    private int reviewCount = 0;

    @Column(nullable = false)
    private boolean popular = false;

    @Column(nullable = false)
    private boolean recommended = false;

    @Column(name = "emergency_supported", nullable = false)
    private boolean emergencySupported = false;

    @Column(name = "dynamic_pricing_factor", nullable = false, precision = 5, scale = 2)
    private BigDecimal dynamicPricingFactor = new BigDecimal("1.00");

    @Column(nullable = false)
    private boolean active = true;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt = Instant.now();

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt = Instant.now();

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getCategoryId() { return categoryId; }
    public void setCategoryId(String categoryId) { this.categoryId = categoryId; }
    public String getSlug() { return slug; }
    public void setSlug(String slug) { this.slug = slug; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public String getShortDescription() { return shortDescription; }
    public void setShortDescription(String shortDescription) { this.shortDescription = shortDescription; }
    public String getDescription() { return description; }
    public void setDescription(String description) { this.description = description; }
    public String getInclusionsJson() { return inclusionsJson; }
    public void setInclusionsJson(String inclusionsJson) { this.inclusionsJson = inclusionsJson; }
    public String getExclusionsJson() { return exclusionsJson; }
    public void setExclusionsJson(String exclusionsJson) { this.exclusionsJson = exclusionsJson; }
    public BigDecimal getBasePrice() { return basePrice; }
    public void setBasePrice(BigDecimal basePrice) { this.basePrice = basePrice; }
    public int getDurationMinutes() { return durationMinutes; }
    public void setDurationMinutes(int durationMinutes) { this.durationMinutes = durationMinutes; }
    public int getWarrantyDays() { return warrantyDays; }
    public void setWarrantyDays(int warrantyDays) { this.warrantyDays = warrantyDays; }
    public String getWarrantyTerms() { return warrantyTerms; }
    public void setWarrantyTerms(String warrantyTerms) { this.warrantyTerms = warrantyTerms; }
    public String getImageUrl() { return imageUrl; }
    public void setImageUrl(String imageUrl) { this.imageUrl = imageUrl; }
    public BigDecimal getRatingAvg() { return ratingAvg; }
    public void setRatingAvg(BigDecimal ratingAvg) { this.ratingAvg = ratingAvg; }
    public int getReviewCount() { return reviewCount; }
    public void setReviewCount(int reviewCount) { this.reviewCount = reviewCount; }
    public boolean isPopular() { return popular; }
    public void setPopular(boolean popular) { this.popular = popular; }
    public boolean isRecommended() { return recommended; }
    public void setRecommended(boolean recommended) { this.recommended = recommended; }
    public boolean isEmergencySupported() { return emergencySupported; }
    public void setEmergencySupported(boolean emergencySupported) { this.emergencySupported = emergencySupported; }
    public BigDecimal getDynamicPricingFactor() { return dynamicPricingFactor; }
    public void setDynamicPricingFactor(BigDecimal dynamicPricingFactor) { this.dynamicPricingFactor = dynamicPricingFactor; }
    public boolean isActive() { return active; }
    public void setActive(boolean active) { this.active = active; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(Instant updatedAt) { this.updatedAt = updatedAt; }
}
