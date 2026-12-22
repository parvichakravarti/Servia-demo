package in.servia.app.provider.repository;

import in.servia.app.provider.entity.ProviderAvailabilityEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface ProviderAvailabilityRepository extends JpaRepository<ProviderAvailabilityEntity, String> {
    List<ProviderAvailabilityEntity> findByProviderId(String providerId);
}
