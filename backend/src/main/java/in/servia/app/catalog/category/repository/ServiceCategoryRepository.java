package in.servia.app.catalog.category.repository;

import in.servia.app.catalog.category.entity.ServiceCategoryEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface ServiceCategoryRepository extends JpaRepository<ServiceCategoryEntity, String> {
    List<ServiceCategoryEntity> findByActiveTrueOrderByDisplayOrderAsc();
    List<ServiceCategoryEntity> findAllByOrderByDisplayOrderAsc();
}
