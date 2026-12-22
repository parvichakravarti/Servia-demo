package in.servia.app.customer.repository;

import in.servia.app.customer.entity.CorporateAccountEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface CorporateAccountRepository extends JpaRepository<CorporateAccountEntity, String> {
    List<CorporateAccountEntity> findByOwnerUserId(String ownerUserId);
}
