package in.servia.app.coupon.repository;

import in.servia.app.coupon.entity.CouponEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;

public interface CouponRepository extends JpaRepository<CouponEntity, String> {
    Optional<CouponEntity> findByCodeIgnoreCase(String code);
    List<CouponEntity> findByActiveTrueOrderByCreatedAtDesc();
}
