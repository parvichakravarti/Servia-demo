package in.servia.app.provider.entity;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.Instant;

@Entity
@Table(name = "providers")
public class ProviderEntity {

    @Id
    @Column(length = 36)
    private String id;

    @Column(name = "user_id", nullable = false, unique = true, length = 36)
    private String userId;

    @Column(name = "business_name", nullable = false, length = 160)
    private String businessName;

    @Column(columnDefinition = "TEXT")
    private String bio;

    @Column(name = "experience_years", nullable = false)
    private int experienceYears = 1;

    @Column(name = "service_city", nullable = false, length = 80)
    private String serviceCity = "Gurgaon";

    @Column(name = "service_area", nullable = false, length = 160)
    private String serviceArea = "DLF Phase 3";

    @Column(nullable = false)
    private double latitude = 28.4946;

    @Column(nullable = false)
    private double longitude = 77.0895;

    @Column(name = "verification_status", nullable = false, length = 32)
    private String verificationStatus = "PENDING_VERIFICATION";

    @Column(name = "background_verified", nullable = false)
    private boolean backgroundVerified = false;

    @Column(name = "verified_badge", nullable = false)
    private boolean verifiedBadge = false;

    @Column(name = "online_available", nullable = false)
    private boolean onlineAvailable = true;

    @Column(name = "rating_avg", nullable = false, precision = 3, scale = 2)
    private BigDecimal ratingAvg = new BigDecimal("4.80");

    @Column(name = "total_reviews", nullable = false)
    private int totalReviews = 0;

    @Column(name = "completed_jobs", nullable = false)
    private int completedJobs = 0;

    @Column(name = "cancelled_jobs", nullable = false)
    private int cancelledJobs = 0;

    @Column(name = "accepted_jobs", nullable = false)
    private int acceptedJobs = 0;

    @Column(name = "total_offers", nullable = false)
    private int totalOffers = 0;

    @Column(name = "ranking_score", nullable = false, precision = 6, scale = 2)
    private BigDecimal rankingScore = new BigDecimal("80.00");

    @Column(name = "created_at", nullable = false)
    private Instant createdAt = Instant.now();

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt = Instant.now();

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getUserId() { return userId; }
    public void setUserId(String userId) { this.userId = userId; }
    public String getBusinessName() { return businessName; }
    public void setBusinessName(String businessName) { this.businessName = businessName; }
    public String getBio() { return bio; }
    public void setBio(String bio) { this.bio = bio; }
    public int getExperienceYears() { return experienceYears; }
    public void setExperienceYears(int experienceYears) { this.experienceYears = experienceYears; }
    public String getServiceCity() { return serviceCity; }
    public void setServiceCity(String serviceCity) { this.serviceCity = serviceCity; }
    public String getServiceArea() { return serviceArea; }
    public void setServiceArea(String serviceArea) { this.serviceArea = serviceArea; }
    public double getLatitude() { return latitude; }
    public void setLatitude(double latitude) { this.latitude = latitude; }
    public double getLongitude() { return longitude; }
    public void setLongitude(double longitude) { this.longitude = longitude; }
    public String getVerificationStatus() { return verificationStatus; }
    public void setVerificationStatus(String verificationStatus) { this.verificationStatus = verificationStatus; }
    public boolean isBackgroundVerified() { return backgroundVerified; }
    public void setBackgroundVerified(boolean backgroundVerified) { this.backgroundVerified = backgroundVerified; }
    public boolean isVerifiedBadge() { return verifiedBadge; }
    public void setVerifiedBadge(boolean verifiedBadge) { this.verifiedBadge = verifiedBadge; }
    public boolean isOnlineAvailable() { return onlineAvailable; }
    public void setOnlineAvailable(boolean onlineAvailable) { this.onlineAvailable = onlineAvailable; }
    public BigDecimal getRatingAvg() { return ratingAvg; }
    public void setRatingAvg(BigDecimal ratingAvg) { this.ratingAvg = ratingAvg; }
    public int getTotalReviews() { return totalReviews; }
    public void setTotalReviews(int totalReviews) { this.totalReviews = totalReviews; }
    public int getCompletedJobs() { return completedJobs; }
    public void setCompletedJobs(int completedJobs) { this.completedJobs = completedJobs; }
    public int getCancelledJobs() { return cancelledJobs; }
    public void setCancelledJobs(int cancelledJobs) { this.cancelledJobs = cancelledJobs; }
    public int getAcceptedJobs() { return acceptedJobs; }
    public void setAcceptedJobs(int acceptedJobs) { this.acceptedJobs = acceptedJobs; }
    public int getTotalOffers() { return totalOffers; }
    public void setTotalOffers(int totalOffers) { this.totalOffers = totalOffers; }
    public BigDecimal getRankingScore() { return rankingScore; }
    public void setRankingScore(BigDecimal rankingScore) { this.rankingScore = rankingScore; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(Instant updatedAt) { this.updatedAt = updatedAt; }
}
