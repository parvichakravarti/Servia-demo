package in.servia.app.address.repository;

import in.servia.app.address.entity.AddressEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface AddressRepository extends JpaRepository<AddressEntity, String> {
    List<AddressEntity> findByUserIdOrderByIsDefaultDescCreatedAtDesc(String userId);
}
