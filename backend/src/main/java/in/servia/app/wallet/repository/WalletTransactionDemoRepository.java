package in.servia.app.wallet.repository;

import in.servia.app.wallet.entity.WalletTransactionDemoEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface WalletTransactionDemoRepository extends JpaRepository<WalletTransactionDemoEntity, String> {
    List<WalletTransactionDemoEntity> findByWalletIdOrderByCreatedAtDesc(String walletId);
}
