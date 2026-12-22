package in.servia.app.customer.repository;

import in.servia.app.customer.entity.CustomerEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.Optional;

public interface CustomerRepository extends JpaRepository<CustomerEntity, String> {
    Optional<CustomerEntity> findByUserId(String userId);
    Optional<CustomerEntity> findByReferralCode(String referralCode);
}
