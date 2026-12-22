package in.servia.app.provider.repository;

import in.servia.app.provider.entity.ProviderAttendanceEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;

public interface ProviderAttendanceRepository extends JpaRepository<ProviderAttendanceEntity, String> {
    List<ProviderAttendanceEntity> findByProviderIdOrderByAttendanceDateDesc(String providerId);
    Optional<ProviderAttendanceEntity> findByProviderIdAndAttendanceDate(String providerId, String attendanceDate);
}
