package in.servia.app.booking.repository;

import in.servia.app.booking.entity.BookingStatusHistoryEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface BookingStatusHistoryRepository extends JpaRepository<BookingStatusHistoryEntity, String> {
    List<BookingStatusHistoryEntity> findByBookingIdOrderByCreatedAtAsc(String bookingId);
}
