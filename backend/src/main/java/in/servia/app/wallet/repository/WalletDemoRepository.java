package in.servia.app.wallet.repository;

import in.servia.app.wallet.entity.WalletDemoEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.Optional;

public interface WalletDemoRepository extends JpaRepository<WalletDemoEntity, String> {
    Optional<WalletDemoEntity> findByUserId(String userId);
}
