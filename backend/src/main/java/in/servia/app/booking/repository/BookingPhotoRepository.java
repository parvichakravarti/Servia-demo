package in.servia.app.booking.repository;

import in.servia.app.booking.entity.BookingPhotoEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface BookingPhotoRepository extends JpaRepository<BookingPhotoEntity, String> {
    List<BookingPhotoEntity> findByBookingIdOrderByCreatedAtAsc(String bookingId);
}
