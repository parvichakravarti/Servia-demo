package in.servia.app.booking.repository;

import in.servia.app.booking.entity.BookingAssignmentEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface BookingAssignmentRepository extends JpaRepository<BookingAssignmentEntity, String> {
    List<BookingAssignmentEntity> findByBookingIdOrderByCreatedAtDesc(String bookingId);
    List<BookingAssignmentEntity> findByProviderIdOrderByCreatedAtDesc(String providerId);
}
