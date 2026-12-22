package in.servia.app.provider.repository;

import in.servia.app.provider.entity.ProviderSkillEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface ProviderSkillRepository extends JpaRepository<ProviderSkillEntity, String> {
    List<ProviderSkillEntity> findByProviderId(String providerId);
    List<ProviderSkillEntity> findByCategoryId(String categoryId);
}
