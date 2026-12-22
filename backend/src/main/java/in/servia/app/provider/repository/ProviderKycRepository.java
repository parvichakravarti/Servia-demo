package in.servia.app.provider.repository;

import in.servia.app.provider.entity.ProviderKycEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface ProviderKycRepository extends JpaRepository<ProviderKycEntity, String> {
    List<ProviderKycEntity> findByProviderIdOrderByCreatedAtDesc(String providerId);
}
