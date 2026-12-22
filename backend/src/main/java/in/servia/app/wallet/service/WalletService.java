package in.servia.app.wallet.service;

import in.servia.app.wallet.entity.WalletDemoEntity;
import in.servia.app.wallet.entity.WalletTransactionDemoEntity;
import in.servia.app.wallet.repository.WalletDemoRepository;
import in.servia.app.wallet.repository.WalletTransactionDemoRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@Service
public class WalletService {

    private final WalletDemoRepository walletRepo;
    private final WalletTransactionDemoRepository txRepo;

    public WalletService(WalletDemoRepository walletRepo, WalletTransactionDemoRepository txRepo) {
        this.walletRepo = walletRepo;
        this.txRepo = txRepo;
    }

    public WalletDemoEntity getOrCreate(String userId) {
        return walletRepo.findByUserId(userId).orElseGet(() -> {
            WalletDemoEntity w = new WalletDemoEntity();
            w.setId(UUID.randomUUID().toString());
            w.setUserId(userId);
            w.setBalance(new BigDecimal("500.00"));
            return walletRepo.save(w);
        });
    }

    public Map<String, Object> summary(String userId) {
        WalletDemoEntity w = getOrCreate(userId);
        List<WalletTransactionDemoEntity> txs = txRepo.findByWalletIdOrderByCreatedAtDesc(w.getId());
        return Map.of(
                "wallet", w,
                "transactions", txs,
                "mode", "DEMO / TEST MODE"
        );
    }

    @Transactional
    public WalletDemoEntity credit(String userId, BigDecimal amount, String title, String refId) {
        if (amount == null || amount.compareTo(BigDecimal.ZERO) <= 0) {
            throw new IllegalArgumentException("Amount must be positive");
        }
        WalletDemoEntity w = getOrCreate(userId);
        w.setBalance(w.getBalance().add(amount));
        w.setUpdatedAt(Instant.now());
        walletRepo.save(w);

        WalletTransactionDemoEntity tx = new WalletTransactionDemoEntity();
        tx.setId(UUID.randomUUID().toString());
        tx.setWalletId(w.getId());
        tx.setTxType("CREDIT");
        tx.setAmount(amount);
        tx.setTitle(title + " (DEMO)");
        tx.setReferenceId(refId);
        txRepo.save(tx);
        return w;
    }

    @Transactional
    public WalletDemoEntity debit(String userId, BigDecimal amount, String title, String refId) {
        if (amount == null || amount.compareTo(BigDecimal.ZERO) <= 0) {
            throw new IllegalArgumentException("Amount must be positive");
        }
        WalletDemoEntity w = getOrCreate(userId);
        if (w.getBalance().compareTo(amount) < 0) {
            throw new IllegalStateException("Insufficient demo wallet balance");
        }
        w.setBalance(w.getBalance().subtract(amount));
        w.setUpdatedAt(Instant.now());
        walletRepo.save(w);

        WalletTransactionDemoEntity tx = new WalletTransactionDemoEntity();
        tx.setId(UUID.randomUUID().toString());
        tx.setWalletId(w.getId());
        tx.setTxType("DEBIT");
        tx.setAmount(amount);
        tx.setTitle(title + " (DEMO)");
        tx.setReferenceId(refId);
        txRepo.save(tx);
        return w;
    }
}
