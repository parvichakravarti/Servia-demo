package in.servia.app.coupon.service;

import in.servia.app.coupon.entity.CouponEntity;
import in.servia.app.coupon.repository.CouponRepository;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Service
public class CouponService {

    private final CouponRepository couponRepo;

    public CouponService(CouponRepository couponRepo) {
        this.couponRepo = couponRepo;
    }

    public List<CouponEntity> activeCoupons() {
        Instant now = Instant.now();
        return couponRepo.findByActiveTrueOrderByCreatedAtDesc().stream()
                .filter(c -> !c.getExpiresAt().isBefore(now) && c.getUsedCount() < c.getUsageLimit())
                .toList();
    }

    public Map<String, Object> validateCoupon(String rawCode, BigDecimal amount) {
        String code = rawCode == null ? "" : rawCode.trim().toUpperCase();
        BigDecimal bookingAmount = amount == null ? BigDecimal.ZERO : amount;
        Map<String, Object> res = new LinkedHashMap<>();
        res.put("code", code);

        if (code.isBlank()) {
            res.put("valid", false);
            res.put("discountAmount", BigDecimal.ZERO);
            res.put("message", "Coupon code is empty");
            return res;
        }

        CouponEntity coupon = couponRepo.findByCodeIgnoreCase(code).orElse(null);
        Instant now = Instant.now();
        if (coupon == null || !coupon.isActive() || coupon.getExpiresAt().isBefore(now) || coupon.getStartAt().isAfter(now)) {
            res.put("valid", false);
            res.put("discountAmount", BigDecimal.ZERO);
            res.put("message", "Invalid or expired coupon");
            return res;
        }
        if (coupon.getUsedCount() >= coupon.getUsageLimit()) {
            res.put("valid", false);
            res.put("discountAmount", BigDecimal.ZERO);
            res.put("message", "Coupon usage limit reached");
            return res;
        }
        if (bookingAmount.compareTo(coupon.getMinBookingAmount()) < 0) {
            res.put("valid", false);
            res.put("discountAmount", BigDecimal.ZERO);
            res.put("message", "Minimum booking amount is INR " + coupon.getMinBookingAmount());
            return res;
        }

        BigDecimal discount = computeDiscount(coupon, bookingAmount);
        res.put("valid", true);
        res.put("discountType", coupon.getDiscountType());
        res.put("discountValue", coupon.getDiscountValue());
        res.put("discountAmount", discount);
        res.put("discountPercent", "PERCENT".equalsIgnoreCase(coupon.getDiscountType()) ? coupon.getDiscountValue() : 0);
        res.put("title", coupon.getTitle());
        res.put("message", "Coupon applied: saved INR " + discount);
        return res;
    }

    public BigDecimal computeDiscount(CouponEntity coupon, BigDecimal amount) {
        BigDecimal raw;
        if ("PERCENT".equalsIgnoreCase(coupon.getDiscountType())) {
            raw = amount.multiply(coupon.getDiscountValue())
                    .divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
        } else {
            raw = coupon.getDiscountValue();
        }
        if (raw.compareTo(coupon.getMaxDiscountAmount()) > 0) {
            raw = coupon.getMaxDiscountAmount();
        }
        if (raw.compareTo(amount) > 0) {
            raw = amount;
        }
        return raw.setScale(2, RoundingMode.HALF_UP);
    }
}
