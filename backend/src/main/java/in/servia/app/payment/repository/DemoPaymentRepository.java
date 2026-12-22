package in.servia.app.payment.repository;

import in.servia.app.payment.entity.DemoPaymentEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;

public interface DemoPaymentRepository extends JpaRepository<DemoPaymentEntity, String> {
    Optional<DemoPaymentEntity> findByIdempotencyKey(String idempotencyKey);
    List<DemoPaymentEntity> findByBookingIdOrderByCreatedAtDesc(String bookingId);
    List<DemoPaymentEntity> findByCustomerIdOrderByCreatedAtDesc(String customerId);
    List<DemoPaymentEntity> findAllByOrderByCreatedAtDesc();
}
