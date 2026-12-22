package in.servia.app.payment.repository;

import in.servia.app.payment.entity.DemoInvoiceEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;

public interface DemoInvoiceRepository extends JpaRepository<DemoInvoiceEntity, String> {
    Optional<DemoInvoiceEntity> findByBookingId(String bookingId);
    List<DemoInvoiceEntity> findAllByOrderByIssuedAtDesc();
}
