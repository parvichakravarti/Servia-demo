package in.servia.app.audit.service;

import in.servia.app.audit.entity.AppSettingEntity;
import in.servia.app.audit.entity.AuditLogEntity;
import in.servia.app.audit.entity.FraudFlagEntity;
import in.servia.app.audit.repository.AppSettingRepository;
import in.servia.app.audit.repository.AuditLogRepository;
import in.servia.app.audit.repository.FraudFlagRepository;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

@Service
public class AuditService {

    private final AuditLogRepository auditRepo;
    private final FraudFlagRepository fraudRepo;
    private final AppSettingRepository settingRepo;

    public AuditService(AuditLogRepository auditRepo, FraudFlagRepository fraudRepo, AppSettingRepository settingRepo) {
        this.auditRepo = auditRepo;
        this.fraudRepo = fraudRepo;
        this.settingRepo = settingRepo;
    }

    public void log(String actorUserId, String actorRole, String action, String entityType, String entityId, String details) {
        AuditLogEntity e = new AuditLogEntity();
        e.setId(UUID.randomUUID().toString());
        e.setActorUserId(actorUserId);
        e.setActorRole(actorRole == null ? "SYSTEM" : actorRole);
        e.setAction(action);
        e.setEntityType(entityType);
        e.setEntityId(entityId);
        e.setDetails(details);
        e.setCreatedAt(Instant.now());
        auditRepo.save(e);
    }

    public void flagFraud(String userId, String ruleCode, String severity, String details) {
        FraudFlagEntity f = new FraudFlagEntity();
        f.setId(UUID.randomUUID().toString());
        f.setUserId(userId);
        f.setRuleCode(ruleCode);
        f.setSeverity(severity);
        f.setDetails(details);
        f.setCreatedAt(Instant.now());
        fraudRepo.save(f);
    }

    public List<AuditLogEntity> recentLogs() {
        return auditRepo.findTop100ByOrderByCreatedAtDesc();
    }

    public List<FraudFlagEntity> allFraudFlags() {
        return fraudRepo.findAllByOrderByCreatedAtDesc();
    }

    public FraudFlagEntity resolveFraudFlag(String id) {
        FraudFlagEntity f = fraudRepo.findById(id).orElseThrow();
        f.setResolved(true);
        return fraudRepo.save(f);
    }

    public List<AppSettingEntity> allSettings() {
        return settingRepo.findAll();
    }

    public AppSettingEntity updateSetting(String key, String value) {
        AppSettingEntity s = settingRepo.findById(key).orElseGet(() -> {
            AppSettingEntity n = new AppSettingEntity();
            n.setSettingKey(key);
            return n;
        });
        s.setSettingValue(value);
        s.setUpdatedAt(Instant.now());
        return settingRepo.save(s);
    }

    public BigDecimal getDecimalSetting(String key, BigDecimal fallback) {
        return settingRepo.findById(key)
                .map(s -> {
                    try { return new BigDecimal(s.getSettingValue()); }
                    catch (NumberFormatException ex) { return fallback; }
                })
                .orElse(fallback);
    }
}
