package in.servia.app.membership.entity;

import jakarta.persistence.*;
import java.math.BigDecimal;

@Entity
@Table(name = "amc_plans")
public class AmcPlanEntity {
    @Id
    @Column(length = 36)
    private String id;

    @Column(nullable = false, length = 140)
    private String name;

    @Column(name = "category_id", nullable = false, length = 36)
    private String categoryId;

    @Column(nullable = false, columnDefinition = "TEXT")
    private String description;

    @Column(name = "visits_included", nullable = false)
    private int visitsIncluded = 4;

    @Column(name = "duration_months", nullable = false)
    private int durationMonths = 12;

    @Column(nullable = false, precision = 12, scale = 2)
    private BigDecimal price;

    @Column(nullable = false)
    private boolean active = true;

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public String getCategoryId() { return categoryId; }
    public void setCategoryId(String categoryId) { this.categoryId = categoryId; }
    public String getDescription() { return description; }
    public void setDescription(String description) { this.description = description; }
    public int getVisitsIncluded() { return visitsIncluded; }
    public void setVisitsIncluded(int visitsIncluded) { this.visitsIncluded = visitsIncluded; }
    public int getDurationMonths() { return durationMonths; }
    public void setDurationMonths(int durationMonths) { this.durationMonths = durationMonths; }
    public BigDecimal getPrice() { return price; }
    public void setPrice(BigDecimal price) { this.price = price; }
    public boolean isActive() { return active; }
    public void setActive(boolean active) { this.active = active; }
}
