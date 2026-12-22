package in.servia.app.provider.entity;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "provider_attendance")
public class ProviderAttendanceEntity {
    @Id
    @Column(length = 36)
    private String id;

    @Column(name = "provider_id", nullable = false, length = 36)
    private String providerId;

    @Column(name = "attendance_date", nullable = false, length = 20)
    private String attendanceDate;

    @Column(name = "check_in_at")
    private Instant checkInAt;

    @Column(name = "check_out_at")
    private Instant checkOutAt;

    @Column(nullable = false, length = 24)
    private String status = "PRESENT";

    @Column(length = 255)
    private String notes;

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getProviderId() { return providerId; }
    public void setProviderId(String providerId) { this.providerId = providerId; }
    public String getAttendanceDate() { return attendanceDate; }
    public void setAttendanceDate(String attendanceDate) { this.attendanceDate = attendanceDate; }
    public Instant getCheckInAt() { return checkInAt; }
    public void setCheckInAt(Instant checkInAt) { this.checkInAt = checkInAt; }
    public Instant getCheckOutAt() { return checkOutAt; }
    public void setCheckOutAt(Instant checkOutAt) { this.checkOutAt = checkOutAt; }
    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
    public String getNotes() { return notes; }
    public void setNotes(String notes) { this.notes = notes; }
}
