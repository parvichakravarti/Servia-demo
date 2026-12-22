package in.servia.app.refund.repository;

import in.servia.app.refund.entity.DemoRefundEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface DemoRefundRepository extends JpaRepository<DemoRefundEntity, String> {
    List<DemoRefundEntity> findByCustomerIdOrderByCreatedAtDesc(String customerId);
    List<DemoRefundEntity> findByBookingIdOrderByCreatedAtDesc(String bookingId);
    List<DemoRefundEntity> findAllByOrderByCreatedAtDesc();
}
