package in.servia.app.notification.entity;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "notification_templates")
public class NotificationTemplateEntity {
    @Id
    @Column(name = "template_key", length = 80)
    private String templateKey;

    @Column(name = "title_template", nullable = false, length = 160)
    private String titleTemplate;

    @Column(name = "body_template", nullable = false, columnDefinition = "TEXT")
    private String bodyTemplate;

    @Column(nullable = false, length = 24)
    private String channel = "PUSH_DEMO";

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt = Instant.now();

    public String getTemplateKey() { return templateKey; }
    public void setTemplateKey(String templateKey) { this.templateKey = templateKey; }
    public String getTitleTemplate() { return titleTemplate; }
    public void setTitleTemplate(String titleTemplate) { this.titleTemplate = titleTemplate; }
    public String getBodyTemplate() { return bodyTemplate; }
    public void setBodyTemplate(String bodyTemplate) { this.bodyTemplate = bodyTemplate; }
    public String getChannel() { return channel; }
    public void setChannel(String channel) { this.channel = channel; }
    public Instant getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(Instant updatedAt) { this.updatedAt = updatedAt; }
}
