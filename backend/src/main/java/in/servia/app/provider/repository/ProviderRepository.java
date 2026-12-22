package in.servia.app.provider.repository;

import in.servia.app.provider.entity.ProviderEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;

public interface ProviderRepository extends JpaRepository<ProviderEntity, String> {
    Optional<ProviderEntity> findByUserId(String userId);
    List<ProviderEntity> findByVerificationStatus(String verificationStatus);
    List<ProviderEntity> findByVerificationStatusAndOnlineAvailableTrue(String verificationStatus);
}
