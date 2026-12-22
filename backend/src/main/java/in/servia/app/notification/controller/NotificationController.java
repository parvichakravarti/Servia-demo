package in.servia.app.notification.controller;

import in.servia.app.notification.entity.NotificationEntity;
import in.servia.app.notification.entity.NotificationPreferenceEntity;
import in.servia.app.notification.service.NotificationService;
import in.servia.app.security.SecurityUtils;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/notifications")
public class NotificationController {

    private final NotificationService notificationService;

    public NotificationController(NotificationService notificationService) {
        this.notificationService = notificationService;
    }

    @GetMapping
    public Map<String, Object> list() {
        String userId = SecurityUtils.currentUserId();
        List<NotificationEntity> items = notificationService.listForUser(userId);
        return Map.of(
                "items", items,
                "unreadCount", notificationService.unreadCount(userId),
                "channelNote", "In-app + local notification simulation (FCM requires Firebase server credentials)"
        );
    }

    @PatchMapping("/{id}/read")
    public NotificationEntity markRead(@PathVariable String id) {
        return notificationService.markRead(SecurityUtils.currentUserId(), id);
    }

    @GetMapping("/preferences")
    public NotificationPreferenceEntity getPreferences() {
        return notificationService.getPreferences(SecurityUtils.currentUserId());
    }

    @PutMapping("/preferences")
    public NotificationPreferenceEntity updatePreferences(@RequestBody Map<String, Boolean> body) {
        return notificationService.updatePreferences(
                SecurityUtils.currentUserId(),
                body.getOrDefault("bookingUpdates", true),
                body.getOrDefault("promotions", true),
                body.getOrDefault("reminders", true),
                body.getOrDefault("chatMessages", true)
        );
    }
}
