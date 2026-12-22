package in.servia.app.coupon.controller;

import in.servia.app.coupon.entity.CouponEntity;
import in.servia.app.coupon.service.CouponService;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/coupons")
public class CouponController {

    private final CouponService couponService;

    public CouponController(CouponService couponService) {
        this.couponService = couponService;
    }

    @GetMapping("/active")
    public List<CouponEntity> active() {
        return couponService.activeCoupons();
    }

    @PostMapping("/validate")
    public Map<String, Object> validate(@RequestBody Map<String, Object> body) {
        String code = String.valueOf(body.getOrDefault("code", ""));
        BigDecimal amount = new BigDecimal(String.valueOf(body.getOrDefault("amount", "500")));
        return couponService.validateCoupon(code, amount);
    }
}
