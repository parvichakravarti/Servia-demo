package in.servia.app.customer.entity;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "favourites")
public class FavouriteEntity {

    @Id
    @Column(length = 36)
    private String id;

    @Column(name = "customer_id", nullable = false, length = 36)
    private String customerId;

    @Column(name = "service_id", length = 36)
    private String serviceId;

    @Column(name = "provider_id", length = 36)
    private String providerId;

    @Column(name = "fav_type", nullable = false, length = 20)
    private String favType = "SERVICE";

    @Column(name = "created_at", nullable = false)
    private Instant createdAt = Instant.now();

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getCustomerId() { return customerId; }
    public void setCustomerId(String customerId) { this.customerId = customerId; }
    public String getServiceId() { return serviceId; }
    public void setServiceId(String serviceId) { this.serviceId = serviceId; }
    public String getProviderId() { return providerId; }
    public void setProviderId(String providerId) { this.providerId = providerId; }
    public String getFavType() { return favType; }
    public void setFavType(String favType) { this.favType = favType; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
}
