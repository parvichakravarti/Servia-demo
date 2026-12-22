package in.servia.app.refund.controller;

import in.servia.app.refund.entity.DemoRefundEntity;
import in.servia.app.refund.service.RefundService;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/refunds")
public class RefundController {

    private final RefundService refundService;

    public RefundController(RefundService refundService) {
        this.refundService = refundService;
    }

    @GetMapping
    public List<DemoRefundEntity> list() {
        return refundService.listForCurrentUser();
    }

    @PostMapping
    public DemoRefundEntity request(@RequestBody Map<String, String> body) {
        return refundService.requestRefund(body.get("bookingId"), body.get("reason"));
    }
}
