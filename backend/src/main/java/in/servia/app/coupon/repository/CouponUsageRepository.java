package in.servia.app.coupon.repository;

import in.servia.app.coupon.entity.CouponUsageEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface CouponUsageRepository extends JpaRepository<CouponUsageEntity, String> {
    List<CouponUsageEntity> findByCustomerId(String customerId);
    long countByCouponIdAndCustomerId(String couponId, String customerId);
}
