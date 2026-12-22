package in.servia.app.catalog.service.repository;

import in.servia.app.catalog.service.entity.ServiceItemEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;

public interface ServiceItemRepository extends JpaRepository<ServiceItemEntity, String> {
    List<ServiceItemEntity> findByActiveTrueOrderByPopularDescRatingAvgDesc();
    List<ServiceItemEntity> findByCategoryIdAndActiveTrue(String categoryId);
    Optional<ServiceItemEntity> findBySlug(String slug);
}
