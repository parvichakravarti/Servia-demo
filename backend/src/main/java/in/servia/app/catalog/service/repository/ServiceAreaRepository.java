package in.servia.app.catalog.service.repository;

import in.servia.app.catalog.service.entity.ServiceAreaEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface ServiceAreaRepository extends JpaRepository<ServiceAreaEntity, String> {
    List<ServiceAreaEntity> findByActiveTrue();
    List<ServiceAreaEntity> findByCityIgnoreCaseAndActiveTrue(String city);
}
