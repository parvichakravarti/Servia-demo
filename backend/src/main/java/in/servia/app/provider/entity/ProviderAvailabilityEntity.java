package in.servia.app.provider.entity;

import jakarta.persistence.*;

@Entity
@Table(name = "provider_availability")
public class ProviderAvailabilityEntity {
    @Id
    @Column(length = 36)
    private String id;

    @Column(name = "provider_id", nullable = false, length = 36)
    private String providerId;

    @Column(name = "day_of_week", nullable = false, length = 16)
    private String dayOfWeek;

    @Column(name = "start_time", nullable = false, length = 10)
    private String startTime = "09:00";

    @Column(name = "end_time", nullable = false, length = 10)
    private String endTime = "20:00";

    @Column(name = "break_start", length = 10)
    private String breakStart = "13:00";

    @Column(name = "break_end", length = 10)
    private String breakEnd = "14:00";

    @Column(name = "is_leave", nullable = false)
    private boolean leave = false;

    @Column(name = "leave_date", length = 20)
    private String leaveDate;

    @Column(name = "leave_reason", length = 255)
    private String leaveReason;

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getProviderId() { return providerId; }
    public void setProviderId(String providerId) { this.providerId = providerId; }
    public String getDayOfWeek() { return dayOfWeek; }
    public void setDayOfWeek(String dayOfWeek) { this.dayOfWeek = dayOfWeek; }
    public String getStartTime() { return startTime; }
    public void setStartTime(String startTime) { this.startTime = startTime; }
    public String getEndTime() { return endTime; }
    public void setEndTime(String endTime) { this.endTime = endTime; }
    public String getBreakStart() { return breakStart; }
    public void setBreakStart(String breakStart) { this.breakStart = breakStart; }
    public String getBreakEnd() { return breakEnd; }
    public void setBreakEnd(String breakEnd) { this.breakEnd = breakEnd; }
    public boolean isLeave() { return leave; }
    public void setLeave(boolean leave) { this.leave = leave; }
    public String getLeaveDate() { return leaveDate; }
    public void setLeaveDate(String leaveDate) { this.leaveDate = leaveDate; }
    public String getLeaveReason() { return leaveReason; }
    public void setLeaveReason(String leaveReason) { this.leaveReason = leaveReason; }
}
