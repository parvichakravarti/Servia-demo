package in.servia.app.review.repository;

import in.servia.app.review.entity.ReviewEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;

public interface ReviewRepository extends JpaRepository<ReviewEntity, String> {
    Optional<ReviewEntity> findByBookingId(String bookingId);
    List<ReviewEntity> findByServiceIdAndModerationStatusOrderByCreatedAtDesc(String serviceId, String moderationStatus);
    List<ReviewEntity> findByProviderIdAndModerationStatusOrderByCreatedAtDesc(String providerId, String moderationStatus);
    List<ReviewEntity> findByCustomerIdOrderByCreatedAtDesc(String customerId);
    List<ReviewEntity> findByReportedTrueOrderByCreatedAtDesc();
}
