package in.servia.app.provider.service;

import in.servia.app.audit.service.AuditService;
import in.servia.app.booking.entity.BookingAssignmentEntity;
import in.servia.app.booking.entity.BookingEntity;
import in.servia.app.booking.repository.BookingAssignmentRepository;
import in.servia.app.booking.repository.BookingRepository;
import in.servia.app.booking.service.BookingService;
import in.servia.app.booking.state.BookingStateMachine;
import in.servia.app.booking.state.BookingStatus;
import in.servia.app.commission.entity.ProviderEarningDemoEntity;
import in.servia.app.commission.repository.ProviderEarningDemoRepository;
import in.servia.app.customer.repository.CustomerRepository;
import in.servia.app.notification.service.NotificationService;
import in.servia.app.payout.entity.ProviderPayoutDemoEntity;
import in.servia.app.payout.repository.ProviderPayoutDemoRepository;
import in.servia.app.provider.entity.*;
import in.servia.app.provider.repository.*;
import in.servia.app.review.repository.ReviewRepository;
import in.servia.app.security.SecurityUtils;
import in.servia.app.user.entity.UserEntity;
import in.servia.app.user.repository.UserRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.*;

@Service
public class ProviderService {

    private final ProviderRepository providerRepo;
    private final ProviderKycRepository kycRepo;
    private final ProviderSkillRepository skillRepo;
    private final ProviderAvailabilityRepository availabilityRepo;
    private final ProviderAttendanceRepository attendanceRepo;
    private final BookingRepository bookingRepo;
    private final BookingAssignmentRepository assignmentRepo;
    private final ProviderEarningDemoRepository earningRepo;
    private final ProviderPayoutDemoRepository payoutRepo;
    private final ReviewRepository reviewRepo;
    private final CustomerRepository customerRepo;
    private final UserRepository userRepo;
    private final BookingStateMachine stateMachine;
    private final BookingService bookingService;
    private final NotificationService notificationService;
    private final AuditService auditService;

    public ProviderService(
            ProviderRepository providerRepo,
            ProviderKycRepository kycRepo,
            ProviderSkillRepository skillRepo,
            ProviderAvailabilityRepository availabilityRepo,
            ProviderAttendanceRepository attendanceRepo,
            BookingRepository bookingRepo,
            BookingAssignmentRepository assignmentRepo,
            ProviderEarningDemoRepository earningRepo,
            ProviderPayoutDemoRepository payoutRepo,
            ReviewRepository reviewRepo,
            CustomerRepository customerRepo,
            UserRepository userRepo,
            BookingStateMachine stateMachine,
            BookingService bookingService,
            NotificationService notificationService,
            AuditService auditService) {
        this.providerRepo = providerRepo;
        this.kycRepo = kycRepo;
        this.skillRepo = skillRepo;
        this.availabilityRepo = availabilityRepo;
        this.attendanceRepo = attendanceRepo;
        this.bookingRepo = bookingRepo;
        this.assignmentRepo = assignmentRepo;
        this.earningRepo = earningRepo;
        this.payoutRepo = payoutRepo;
        this.reviewRepo = reviewRepo;
        this.customerRepo = customerRepo;
        this.userRepo = userRepo;
        this.stateMachine = stateMachine;
        this.bookingService = bookingService;
        this.notificationService = notificationService;
        this.auditService = auditService;
    }

    public ProviderEntity requireCurrentProvider() {
        String userId = SecurityUtils.currentUserId();
        return providerRepo.findByUserId(userId)
                .orElseThrow(() -> new NoSuchElementException("Provider profile not found"));
    }

    public Map<String, Object> dashboard() {
        ProviderEntity p = requireCurrentProvider();
        List<BookingEntity> jobs = bookingRepo.findByProviderIdOrderByCreatedAtDesc(p.getId());
        String today = LocalDate.now().toString();
        long todayCount = jobs.stream().filter(j -> today.equals(j.getScheduledDate())).count();
        long pendingCount = jobs.stream().filter(j -> Set.of("PROVIDER_ASSIGNED", "AWAITING_PROVIDER", "PENDING").contains(j.getStatus())).count();
        long upcomingCount = jobs.stream().filter(j -> Set.of("ACCEPTED", "CONFIRMED", "ON_THE_WAY", "IN_PROGRESS").contains(j.getStatus())).count();

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("provider", p);
        res.put("skills", skillRepo.findByProviderId(p.getId()));
        res.put("todayJobsCount", todayCount);
        res.put("pendingRequestsCount", pendingCount);
        res.put("upcomingJobsCount", upcomingCount);
        res.put("completedJobsCount", p.getCompletedJobs());
        res.put("earnings", earningsSummary(p));
        res.put("performance", performance(p));
        return res;
    }

    @Transactional
    public ProviderEntity toggleOnline(boolean online) {
        ProviderEntity p = requireCurrentProvider();
        p.setOnlineAvailable(online);
        p.setUpdatedAt(Instant.now());
        return providerRepo.save(p);
    }

    public List<Map<String, Object>> leads() {
        ProviderEntity p = requireCurrentProvider();
        return bookingRepo.findByProviderIdOrderByCreatedAtDesc(p.getId()).stream()
                .map(bookingService::toDetailDto)
                .toList();
    }

    @Transactional
    public Map<String, Object> acceptJob(String bookingId) {
        ProviderEntity p = requireCurrentProvider();
        BookingEntity booking = bookingRepo.findById(bookingId)
                .orElseThrow(() -> new NoSuchElementException("Booking not found"));
        if (!p.getId().equals(booking.getProviderId())) {
            throw new IllegalArgumentException("This booking is not assigned to you");
        }
        BookingStatus from = stateMachine.parse(booking.getStatus());
        stateMachine.validateTransition(from, BookingStatus.ACCEPTED);

        booking.setStatus(BookingStatus.ACCEPTED.name());
        booking.setUpdatedAt(Instant.now());
        bookingRepo.save(booking);

        p.setAcceptedJobs(p.getAcceptedJobs() + 1);
        providerRepo.save(p);

        assignmentRepo.findByBookingIdOrderByCreatedAtDesc(booking.getId()).stream()
                .filter(a -> a.getProviderId().equals(p.getId()))
                .findFirst()
                .ifPresent(a -> {
                    a.setStatus("ACCEPTED");
                    a.setRespondedAt(Instant.now());
                    assignmentRepo.save(a);
                });

        bookingService.recordStatus(booking.getId(), from.name(), BookingStatus.ACCEPTED.name(),
                SecurityUtils.currentUserId(), "PROVIDER", "Provider accepted job");

        customerRepo.findById(booking.getCustomerId()).ifPresent(c -> notificationService.notifyUser(
                c.getUserId(),
                p.getBusinessName() + " accepted your booking",
                "Booking " + booking.getBookingNumber() + " is confirmed for " + booking.getSlotLabel(),
                "BOOKING",
                booking.getId()
        ));

        return bookingService.toDetailDto(booking);
    }

    @Transactional
    public Map<String, Object> rejectJob(String bookingId, String reason) {
        if (reason == null || reason.isBlank()) {
            throw new IllegalArgumentException("Mandatory rejection reason is required");
        }
        ProviderEntity p = requireCurrentProvider();
        BookingEntity booking = bookingRepo.findById(bookingId)
                .orElseThrow(() -> new NoSuchElementException("Booking not found"));
        if (!p.getId().equals(booking.getProviderId())) {
            throw new IllegalArgumentException("This booking is not assigned to you");
        }

        String prev = booking.getStatus();
        booking.setRejectionReason(reason.trim());
        booking.setProviderId(null);
        booking.setStatus(BookingStatus.AWAITING_PROVIDER.name());
        booking.setUpdatedAt(Instant.now());
        bookingRepo.save(booking);

        p.setCancelledJobs(p.getCancelledJobs() + 1);
        providerRepo.save(p);

        assignmentRepo.findByBookingIdOrderByCreatedAtDesc(booking.getId()).stream()
                .filter(a -> a.getProviderId().equals(p.getId()))
                .findFirst()
                .ifPresent(a -> {
                    a.setStatus("REJECTED");
                    a.setRejectionReason(reason.trim());
                    a.setRespondedAt(Instant.now());
                    assignmentRepo.save(a);
                });

        bookingService.recordStatus(booking.getId(), prev, BookingStatus.AWAITING_PROVIDER.name(),
                SecurityUtils.currentUserId(), "PROVIDER", "Rejected: " + reason.trim());

        return bookingService.toDetailDto(booking);
    }

    @Transactional
    public ProviderKycEntity submitKyc(String docType, String docNumberMasked, String fileName, String storageKey, String mimeType) {
        ProviderEntity p = requireCurrentProvider();
        ProviderKycEntity kyc = new ProviderKycEntity();
        kyc.setId(UUID.randomUUID().toString());
        kyc.setProviderId(p.getId());
        kyc.setDocType(docType == null ? "IDENTITY" : docType.toUpperCase());
        kyc.setDocNumberMasked(docNumberMasked);
        kyc.setFileName(fileName);
        kyc.setStorageKey(storageKey);
        kyc.setMimeType(mimeType == null ? "application/pdf" : mimeType);
        kyc.setStatus("PENDING");
        kyc = kycRepo.save(kyc);

        auditService.log(SecurityUtils.currentUserId(), "PROVIDER", "SUBMIT_KYC", "PROVIDER_KYC", kyc.getId(), kyc.getDocType());
        return kyc;
    }

    public List<ProviderKycEntity> myKycDocs() {
        return kycRepo.findByProviderIdOrderByCreatedAtDesc(requireCurrentProvider().getId());
    }

    public List<ProviderAvailabilityEntity> myAvailability() {
        return availabilityRepo.findByProviderId(requireCurrentProvider().getId());
    }

    @Transactional
    public ProviderAvailabilityEntity saveAvailability(String dayOfWeek, String startTime, String endTime,
                                                       String breakStart, String breakEnd, boolean isLeave,
                                                       String leaveDate, String leaveReason) {
        ProviderEntity p = requireCurrentProvider();
        ProviderAvailabilityEntity av = new ProviderAvailabilityEntity();
        av.setId(UUID.randomUUID().toString());
        av.setProviderId(p.getId());
        av.setDayOfWeek(dayOfWeek == null ? "MON" : dayOfWeek.toUpperCase());
        av.setStartTime(startTime == null ? "09:00" : startTime);
        av.setEndTime(endTime == null ? "20:00" : endTime);
        av.setBreakStart(breakStart);
        av.setBreakEnd(breakEnd);
        av.setLeave(isLeave);
        av.setLeaveDate(leaveDate);
        av.setLeaveReason(leaveReason);
        return availabilityRepo.save(av);
    }

    @Transactional
    public ProviderAttendanceEntity checkIn(String notes) {
        ProviderEntity p = requireCurrentProvider();
        String today = LocalDate.now().toString();
        ProviderAttendanceEntity att = attendanceRepo.findByProviderIdAndAttendanceDate(p.getId(), today)
                .orElseGet(() -> {
                    ProviderAttendanceEntity a = new ProviderAttendanceEntity();
                    a.setId(UUID.randomUUID().toString());
                    a.setProviderId(p.getId());
                    a.setAttendanceDate(today);
                    return a;
                });
        att.setCheckInAt(Instant.now());
        att.setStatus("PRESENT");
        att.setNotes(notes);
        p.setOnlineAvailable(true);
        providerRepo.save(p);
        return attendanceRepo.save(att);
    }

    @Transactional
    public ProviderAttendanceEntity checkOut() {
        ProviderEntity p = requireCurrentProvider();
        String today = LocalDate.now().toString();
        ProviderAttendanceEntity att = attendanceRepo.findByProviderIdAndAttendanceDate(p.getId(), today)
                .orElseThrow(() -> new NoSuchElementException("No check-in found for today"));
        att.setCheckOutAt(Instant.now());
        p.setOnlineAvailable(false);
        providerRepo.save(p);
        return attendanceRepo.save(att);
    }

    public List<ProviderAttendanceEntity> attendanceHistory() {
        return attendanceRepo.findByProviderIdOrderByAttendanceDateDesc(requireCurrentProvider().getId());
    }

    public Map<String, Object> earningsSummary(ProviderEntity p) {
        List<ProviderEarningDemoEntity> rows = earningRepo.findByProviderIdOrderByCreatedAtDesc(p.getId());
        Instant dayAgo = Instant.now().minus(1, ChronoUnit.DAYS);
        Instant weekAgo = Instant.now().minus(7, ChronoUnit.DAYS);
        Instant monthAgo = Instant.now().minus(30, ChronoUnit.DAYS);

        BigDecimal total = rows.stream().map(ProviderEarningDemoEntity::getNetAmount).reduce(BigDecimal.ZERO, BigDecimal::add);
        BigDecimal daily = rows.stream().filter(r -> r.getCreatedAt().isAfter(dayAgo)).map(ProviderEarningDemoEntity::getNetAmount).reduce(BigDecimal.ZERO, BigDecimal::add);
        BigDecimal weekly = rows.stream().filter(r -> r.getCreatedAt().isAfter(weekAgo)).map(ProviderEarningDemoEntity::getNetAmount).reduce(BigDecimal.ZERO, BigDecimal::add);
        BigDecimal monthly = rows.stream().filter(r -> r.getCreatedAt().isAfter(monthAgo)).map(ProviderEarningDemoEntity::getNetAmount).reduce(BigDecimal.ZERO, BigDecimal::add);
        BigDecimal pending = rows.stream().filter(r -> "PENDING".equals(r.getPayoutStatus())).map(ProviderEarningDemoEntity::getNetAmount).reduce(BigDecimal.ZERO, BigDecimal::add);

        Map<String, Object> map = new LinkedHashMap<>();
        map.put("totalDemoEarnings", total);
        map.put("dailyDemoEarnings", daily);
        map.put("weeklyDemoEarnings", weekly);
        map.put("monthlyDemoEarnings", monthly);
        map.put("pendingPayoutDemo", pending);
        map.put("commissionPercent", auditService.getDecimalSetting("platform.commission_percent", new BigDecimal("15")));
        map.put("jobBreakdown", rows);
        map.put("payoutHistory", payoutRepo.findByProviderIdOrderByCreatedAtDesc(p.getId()));
        map.put("mode", "SIMULATED_DEMO_EARNINGS_ONLY");
        return map;
    }

    @Transactional
    public ProviderPayoutDemoEntity requestDemoPayout() {
        ProviderEntity p = requireCurrentProvider();
        List<ProviderEarningDemoEntity> pendingRows = earningRepo.findByProviderIdOrderByCreatedAtDesc(p.getId()).stream()
                .filter(r -> "PENDING".equals(r.getPayoutStatus()))
                .toList();
        BigDecimal amount = pendingRows.stream()
                .map(ProviderEarningDemoEntity::getNetAmount)
                .reduce(BigDecimal.ZERO, BigDecimal::add);
        if (amount.compareTo(BigDecimal.ZERO) <= 0) {
            throw new IllegalStateException("No pending demo earnings available for payout");
        }
        pendingRows.forEach(r -> r.setPayoutStatus("PAID_DEMO"));
        earningRepo.saveAll(pendingRows);

        ProviderPayoutDemoEntity payout = new ProviderPayoutDemoEntity();
        payout.setId(UUID.randomUUID().toString());
        payout.setProviderId(p.getId());
        payout.setAmount(amount);
        payout.setStatus("PROCESSED_DEMO");
        payout.setReferenceCode("PAYOUT-DEMO-" + UUID.randomUUID().toString().substring(0, 8).toUpperCase());
        payout.setDemoMode(true);
        return payoutRepo.save(payout);
    }

    public Map<String, Object> performance(ProviderEntity p) {
        int offers = Math.max(1, p.getTotalOffers());
        double acceptanceRate = BigDecimal.valueOf((p.getAcceptedJobs() * 100.0) / offers)
                .setScale(1, RoundingMode.HALF_UP).doubleValue();
        int totalOutcome = Math.max(1, p.getCompletedJobs() + p.getCancelledJobs());
        double cancellationRate = BigDecimal.valueOf((p.getCancelledJobs() * 100.0) / totalOutcome)
                .setScale(1, RoundingMode.HALF_UP).doubleValue();

        Map<String, Object> m = new LinkedHashMap<>();
        m.put("ratingAvg", p.getRatingAvg());
        m.put("totalReviews", p.getTotalReviews());
        m.put("completedJobs", p.getCompletedJobs());
        m.put("acceptanceRate", Math.min(100.0, acceptanceRate));
        m.put("cancellationRate", cancellationRate);
        m.put("rankingScore", p.getRankingScore());
        m.put("attendanceDays", attendanceRepo.findByProviderIdOrderByAttendanceDateDesc(p.getId()).size());
        m.put("reviews", reviewRepo.findByProviderIdAndModerationStatusOrderByCreatedAtDesc(p.getId(), "PUBLISHED"));
        return m;
    }

    public List<Map<String, Object>> publicDirectory(String city) {
        return providerRepo.findByVerificationStatus("APPROVED").stream()
                .filter(p -> city == null || city.isBlank() || p.getServiceCity().equalsIgnoreCase(city))
                .map(p -> {
                    UserEntity u = userRepo.findById(p.getUserId()).orElse(null);
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("id", p.getId());
                    m.put("businessName", p.getBusinessName());
                    m.put("fullName", u == null ? p.getBusinessName() : u.getFullName());
                    m.put("city", p.getServiceCity());
                    m.put("area", p.getServiceArea());
                    m.put("ratingAvg", p.getRatingAvg());
                    m.put("completedJobs", p.getCompletedJobs());
                    m.put("verifiedBadge", p.isVerifiedBadge());
                    m.put("backgroundVerified", p.isBackgroundVerified());
                    m.put("onlineAvailable", p.isOnlineAvailable());
                    return m;
                }).toList();
    }
}
