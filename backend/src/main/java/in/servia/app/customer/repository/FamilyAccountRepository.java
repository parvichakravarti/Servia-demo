package in.servia.app.customer.repository;

import in.servia.app.customer.entity.FamilyAccountEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface FamilyAccountRepository extends JpaRepository<FamilyAccountEntity, String> {
    List<FamilyAccountEntity> findByOwnerUserId(String ownerUserId);
}
