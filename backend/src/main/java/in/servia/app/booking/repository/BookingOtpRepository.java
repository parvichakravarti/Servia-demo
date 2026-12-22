package in.servia.app.booking.repository;

import in.servia.app.booking.entity.BookingOtpEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.Optional;

public interface BookingOtpRepository extends JpaRepository<BookingOtpEntity, String> {
    Optional<BookingOtpEntity> findByBookingId(String bookingId);
}
