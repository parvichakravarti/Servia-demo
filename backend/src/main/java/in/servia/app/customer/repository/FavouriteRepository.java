package in.servia.app.customer.repository;

import in.servia.app.customer.entity.FavouriteEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;

public interface FavouriteRepository extends JpaRepository<FavouriteEntity, String> {
    List<FavouriteEntity> findByCustomerId(String customerId);
    Optional<FavouriteEntity> findByCustomerIdAndServiceId(String customerId, String serviceId);
    Optional<FavouriteEntity> findByCustomerIdAndProviderId(String customerId, String providerId);
}
