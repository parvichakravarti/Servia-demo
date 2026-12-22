package in.servia.app.wallet.controller;

import in.servia.app.security.SecurityUtils;
import in.servia.app.wallet.service.WalletService;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.util.Map;

@RestController
@RequestMapping("/api/wallet")
public class WalletController {

    private final WalletService walletService;

    public WalletController(WalletService walletService) {
        this.walletService = walletService;
    }

    @GetMapping
    public Map<String, Object> summary() {
        return walletService.summary(SecurityUtils.currentUserId());
    }

    @PostMapping("/demo-topup")
    public Map<String, Object> topUp(@RequestBody Map<String, Object> body) {
        BigDecimal amount = new BigDecimal(String.valueOf(body.getOrDefault("amount", "500")));
        walletService.credit(SecurityUtils.currentUserId(), amount, "Demo wallet top-up", "TOPUP");
        return walletService.summary(SecurityUtils.currentUserId());
    }
}
