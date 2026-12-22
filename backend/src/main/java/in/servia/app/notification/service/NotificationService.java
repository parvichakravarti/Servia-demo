package in.servia.app.notification.service;

import in.servia.app.notification.entity.NotificationEntity;
import in.servia.app.notification.entity.NotificationPreferenceEntity;
import in.servia.app.notification.entity.NotificationTemplateEntity;
import in.servia.app.notification.repository.NotificationPreferenceRepository;
import in.servia.app.notification.repository.NotificationRepository;
import in.servia.app.notification.repository.NotificationTemplateRepository;
import org.springframework.stereotype.Service;

import java.time.Instant;
import java.util.List;
import java.util.NoSuchElementException;
import java.util.UUID;

@Service
public class NotificationService {

    private final NotificationRepository notificationRepo;
    private final NotificationPreferenceRepository prefRepo;
    private final NotificationTemplateRepository templateRepo;

    public NotificationService(
            NotificationRepository notificationRepo,
            NotificationPreferenceRepository prefRepo,
            NotificationTemplateRepository templateRepo) {
        this.notificationRepo = notificationRepo;
        this.prefRepo = prefRepo;
        this.templateRepo = templateRepo;
    }

    public NotificationEntity notifyUser(String userId, String title, String body, String category, String referenceId) {
        NotificationPreferenceEntity pref = getPreferences(userId);
        if ("PROMOTION".equalsIgnoreCase(category) && !pref.isPromotions()) return null;
        if ("CHAT".equalsIgnoreCase(category) && !pref.isChatMessages()) return null;
        if ("REMINDER".equalsIgnoreCase(category) && !pref.isReminders()) return null;

        NotificationEntity n = new NotificationEntity();
        n.setId(UUID.randomUUID().toString());
        n.setUserId(userId);
        n.setTitle(title);
        n.setBody(body);
        n.setCategory(category == null ? "BOOKING" : category);
        n.setReferenceId(referenceId);
        n.setChannel("IN_APP_DEMO");
        n.setCreatedAt(Instant.now());
        return notificationRepo.save(n);
    }

    public List<NotificationEntity> listForUser(String userId) {
        return notificationRepo.findByUserIdOrderByCreatedAtDesc(userId);
    }

    public long unreadCount(String userId) {
        return notificationRepo.countByUserIdAndReadFalse(userId);
    }

    public NotificationEntity markRead(String userId, String notificationId) {
        NotificationEntity n = notificationRepo.findById(notificationId)
                .orElseThrow(() -> new NoSuchElementException("Notification not found"));
        if (!n.getUserId().equals(userId)) {
            throw new IllegalArgumentException("Notification does not belong to current user");
        }
        n.setRead(true);
        return notificationRepo.save(n);
    }

    public NotificationPreferenceEntity getPreferences(String userId) {
        return prefRepo.findById(userId).orElseGet(() -> {
            NotificationPreferenceEntity p = new NotificationPreferenceEntity();
            p.setUserId(userId);
            p.setUpdatedAt(Instant.now());
            return prefRepo.save(p);
        });
    }

    public NotificationPreferenceEntity updatePreferences(String userId, boolean bookingUpdates, boolean promotions, boolean reminders, boolean chatMessages) {
        NotificationPreferenceEntity p = getPreferences(userId);
        p.setBookingUpdates(bookingUpdates);
        p.setPromotions(promotions);
        p.setReminders(reminders);
        p.setChatMessages(chatMessages);
        p.setUpdatedAt(Instant.now());
        return prefRepo.save(p);
    }

    public List<NotificationTemplateEntity> allTemplates() {
        return templateRepo.findAll();
    }

    public NotificationTemplateEntity saveTemplate(String key, String titleTemplate, String bodyTemplate, String channel) {
        NotificationTemplateEntity t = templateRepo.findById(key).orElseGet(() -> {
            NotificationTemplateEntity nt = new NotificationTemplateEntity();
            nt.setTemplateKey(key);
            return nt;
        });
        t.setTitleTemplate(titleTemplate);
        t.setBodyTemplate(bodyTemplate);
        t.setChannel(channel == null ? "PUSH_DEMO" : channel);
        t.setUpdatedAt(Instant.now());
        return templateRepo.save(t);
    }
}
