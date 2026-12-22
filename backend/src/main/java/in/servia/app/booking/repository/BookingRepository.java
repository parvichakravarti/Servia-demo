package in.servia.app.booking.repository;

import in.servia.app.booking.entity.BookingEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;

public interface BookingRepository extends JpaRepository<BookingEntity, String> {
    Optional<BookingEntity> findByClientBookingId(String clientBookingId);
    Optional<BookingEntity> findByBookingNumber(String bookingNumber);
    List<BookingEntity> findByCustomerIdOrderByCreatedAtDesc(String customerId);
    List<BookingEntity> findByProviderIdOrderByCreatedAtDesc(String providerId);
    List<BookingEntity> findAllByOrderByCreatedAtDesc();
    long countByProviderIdAndStatusIn(String providerId, List<String> statuses);
    long countByStatus(String status);
}
