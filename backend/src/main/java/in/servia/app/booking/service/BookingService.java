package in.servia.app.booking.service;

import in.servia.app.address.entity.AddressEntity;
import in.servia.app.address.repository.AddressRepository;
import in.servia.app.audit.service.AuditService;
import in.servia.app.booking.entity.*;
import in.servia.app.booking.repository.*;
import in.servia.app.booking.state.BookingStateMachine;
import in.servia.app.booking.state.BookingStatus;
import in.servia.app.catalog.category.entity.ServiceCategoryEntity;
import in.servia.app.catalog.category.repository.ServiceCategoryRepository;
import in.servia.app.catalog.service.entity.ServiceItemEntity;
import in.servia.app.catalog.service.repository.ServiceItemRepository;
import in.servia.app.catalog.service.service.CatalogService;
import in.servia.app.commission.entity.ProviderEarningDemoEntity;
import in.servia.app.commission.repository.ProviderEarningDemoRepository;
import in.servia.app.coupon.entity.CouponEntity;
import in.servia.app.coupon.entity.CouponUsageEntity;
import in.servia.app.coupon.repository.CouponRepository;
import in.servia.app.coupon.repository.CouponUsageRepository;
import in.servia.app.coupon.service.CouponService;
import in.servia.app.customer.entity.CustomerEntity;
import in.servia.app.customer.repository.CustomerRepository;
import in.servia.app.dispatch.service.AutoDispatchService;
import in.servia.app.membership.entity.LoyaltyPointEntity;
import in.servia.app.membership.entity.LoyaltyTransactionEntity;
import in.servia.app.membership.entity.MembershipDemoEntity;
import in.servia.app.membership.repository.LoyaltyPointRepository;
import in.servia.app.membership.repository.LoyaltyTransactionRepository;
import in.servia.app.membership.repository.MembershipDemoRepository;
import in.servia.app.notification.service.NotificationService;
import in.servia.app.provider.entity.ProviderEntity;
import in.servia.app.provider.repository.ProviderRepository;
import in.servia.app.security.SecurityUtils;
import in.servia.app.user.entity.UserEntity;
import in.servia.app.user.repository.UserRepository;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.*;

@Service
public class BookingService {

    private final BookingRepository bookingRepo;
    private final BookingStatusHistoryRepository historyRepo;
    private final BookingAssignmentRepository assignmentRepo;
    private final BookingOtpRepository otpRepo;
    private final BookingPhotoRepository photoRepo;
    private final CustomerRepository customerRepo;
    private final ProviderRepository providerRepo;
    private final UserRepository userRepo;
    private final ServiceItemRepository serviceRepo;
    private final ServiceCategoryRepository categoryRepo;
    private final AddressRepository addressRepo;
    private final CouponRepository couponRepo;
    private final CouponUsageRepository couponUsageRepo;
    private final MembershipDemoRepository membershipRepo;
    private final ProviderEarningDemoRepository earningRepo;
    private final LoyaltyPointRepository loyaltyRepo;
    private final LoyaltyTransactionRepository loyaltyTxRepo;
    private final CatalogService catalogService;
    private final CouponService couponService;
    private final AutoDispatchService dispatchService;
    private final BookingStateMachine stateMachine;
    private final NotificationService notificationService;
    private final AuditService auditService;

    public BookingService(
            BookingRepository bookingRepo,
            BookingStatusHistoryRepository historyRepo,
            BookingAssignmentRepository assignmentRepo,
            BookingOtpRepository otpRepo,
            BookingPhotoRepository photoRepo,
            CustomerRepository customerRepo,
            ProviderRepository providerRepo,
            UserRepository userRepo,
            ServiceItemRepository serviceRepo,
            ServiceCategoryRepository categoryRepo,
            AddressRepository addressRepo,
            CouponRepository couponRepo,
            CouponUsageRepository couponUsageRepo,
            MembershipDemoRepository membershipRepo,
            ProviderEarningDemoRepository earningRepo,
            LoyaltyPointRepository loyaltyRepo,
            LoyaltyTransactionRepository loyaltyTxRepo,
            CatalogService catalogService,
            CouponService couponService,
            AutoDispatchService dispatchService,
            BookingStateMachine stateMachine,
            NotificationService notificationService,
            AuditService auditService) {
        this.bookingRepo = bookingRepo;
        this.historyRepo = historyRepo;
        this.assignmentRepo = assignmentRepo;
        this.otpRepo = otpRepo;
        this.photoRepo = photoRepo;
        this.customerRepo = customerRepo;
        this.providerRepo = providerRepo;
        this.userRepo = userRepo;
        this.serviceRepo = serviceRepo;
        this.categoryRepo = categoryRepo;
        this.addressRepo = addressRepo;
        this.couponRepo = couponRepo;
        this.couponUsageRepo = couponUsageRepo;
        this.membershipRepo = membershipRepo;
        this.earningRepo = earningRepo;
        this.loyaltyRepo = loyaltyRepo;
        this.loyaltyTxRepo = loyaltyTxRepo;
        this.catalogService = catalogService;
        this.couponService = couponService;
        this.dispatchService = dispatchService;
        this.stateMachine = stateMachine;
        this.notificationService = notificationService;
        this.auditService = auditService;
    }

    public record CreateBookingCommand(
            String clientBookingId,
            String serviceId,
            String serviceName,
            String addressId,
            String addressText,
            String city,
            Double latitude,
            Double longitude,
            String scheduledDate,
            String slotLabel,
            String instructions,
            String couponCode,
            Boolean emergency,
            String bookingType,
            String recurrencePattern,
            String preferredProviderId
    ) {}

    @Transactional
    public Map<String, Object> createBooking(String userId, CreateBookingCommand cmd) {
        if (cmd.clientBookingId() != null && !cmd.clientBookingId().isBlank()) {
            Optional<BookingEntity> existing = bookingRepo.findByClientBookingId(cmd.clientBookingId().trim());
            if (existing.isPresent()) {
                return toDetailDto(existing.get());
            }
        }

        CustomerEntity customer = customerRepo.findByUserId(userId)
                .orElseThrow(() -> new IllegalStateException("Only registered customers can create bookings"));

        ServiceItemEntity service = resolveService(cmd.serviceId(), cmd.serviceName());
        ServiceCategoryEntity category = categoryRepo.findById(service.getCategoryId())
                .orElseThrow(() -> new NoSuchElementException("Category not found"));

        AddressEntity address = null;
        if (cmd.addressId() != null && !cmd.addressId().isBlank()) {
            address = addressRepo.findById(cmd.addressId()).orElse(null);
        }

        String city = cmd.city() != null && !cmd.city().isBlank()
                ? cmd.city().trim()
                : (address != null ? address.getCity() : "Gurgaon");
        String addressSnapshot = cmd.addressText() != null && !cmd.addressText().isBlank()
                ? cmd.addressText().trim()
                : (address != null ? address.formatted() : "Default Service Address, " + city);
        double lat = cmd.latitude() != null ? cmd.latitude() : (address != null ? address.getLatitude() : 28.4946);
        double lng = cmd.longitude() != null ? cmd.longitude() : (address != null ? address.getLongitude() : 77.0895);

        boolean emergency = Boolean.TRUE.equals(cmd.emergency());
        BigDecimal baseAmount = service.getBasePrice();
        BigDecimal effective = catalogService.computeEffectivePrice(service, city, emergency);
        BigDecimal surcharge = effective.subtract(baseAmount).max(BigDecimal.ZERO);

        BigDecimal discount = BigDecimal.ZERO;
        String appliedCoupon = null;
        if (cmd.couponCode() != null && !cmd.couponCode().isBlank()) {
            Map<String, Object> cRes = couponService.validateCoupon(cmd.couponCode(), effective);
            if (!Boolean.TRUE.equals(cRes.get("valid"))) {
                throw new IllegalArgumentException(String.valueOf(cRes.get("message")));
            }
            discount = (BigDecimal) cRes.get("discountAmount");
            appliedCoupon = String.valueOf(cRes.get("code"));
        } else {
            Optional<MembershipDemoEntity> member = membershipRepo
                    .findFirstByUserIdAndStatusOrderByExpiresAtDesc(userId, "ACTIVE");
            if (member.isPresent() && member.get().getExpiresAt().isAfter(Instant.now())) {
                discount = effective.multiply(BigDecimal.valueOf(member.get().getDiscountPercent()))
                        .divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
                appliedCoupon = "SERVIA_PLUS_" + member.get().getDiscountPercent();
            }
        }

        BigDecimal taxable = effective.subtract(discount).max(BigDecimal.ZERO);
        BigDecimal taxRate = auditService.getDecimalSetting("invoice.tax_rate_percent", new BigDecimal("18"));
        BigDecimal taxAmount = taxable.multiply(taxRate).divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
        BigDecimal totalAmount = taxable.add(taxAmount).setScale(2, RoundingMode.HALF_UP);

        BookingEntity booking = new BookingEntity();
        booking.setId(UUID.randomUUID().toString());
        booking.setBookingNumber("SRV-" + (100000 + new Random().nextInt(900000)));
        booking.setClientBookingId(cmd.clientBookingId() != null && !cmd.clientBookingId().isBlank()
                ? cmd.clientBookingId().trim() : booking.getId());
        booking.setCustomerId(customer.getId());
        booking.setServiceId(service.getId());
        booking.setCategoryId(category.getId());
        booking.setAddressId(address != null ? address.getId() : null);
        booking.setServiceName(service.getName());
        booking.setCategoryName(category.getName());
        booking.setCity(city);
        booking.setAddressSnapshot(addressSnapshot);
        booking.setLatitude(lat);
        booking.setLongitude(lng);
        booking.setScheduledDate(cmd.scheduledDate() == null || cmd.scheduledDate().isBlank()
                ? java.time.LocalDate.now().toString() : cmd.scheduledDate());
        booking.setSlotLabel(cmd.slotLabel() == null || cmd.slotLabel().isBlank()
                ? "04:00 PM - 05:00 PM" : cmd.slotLabel());
        booking.setInstructions(cmd.instructions());
        booking.setBookingType(cmd.bookingType() == null || cmd.bookingType().isBlank()
                ? (emergency ? "EMERGENCY" : "STANDARD") : cmd.bookingType().toUpperCase());
        booking.setRecurrencePattern(cmd.recurrencePattern());
        booking.setEmergency(emergency);
        booking.setBaseAmount(baseAmount);
        booking.setSurchargeAmount(surcharge);
        booking.setDiscountAmount(discount);
        booking.setTaxAmount(taxAmount);
        booking.setTotalAmount(totalAmount);
        booking.setCouponCode(appliedCoupon);
        booking.setStatus(BookingStatus.PENDING.name());
        booking.setSyncStatus("SYNCED");
        booking.setCreatedAt(Instant.now());
        booking.setUpdatedAt(Instant.now());
        booking = bookingRepo.save(booking);

        recordStatus(booking.getId(), null, BookingStatus.PENDING.name(), userId, "CUSTOMER", "Booking created");

        if (appliedCoupon != null && !appliedCoupon.startsWith("SERVIA_PLUS_")) {
            CouponEntity coupon = couponRepo.findByCodeIgnoreCase(appliedCoupon).orElse(null);
            if (coupon != null) {
                coupon.setUsedCount(coupon.getUsedCount() + 1);
                couponRepo.save(coupon);
                CouponUsageEntity cu = new CouponUsageEntity();
                cu.setId(UUID.randomUUID().toString());
                cu.setCouponId(coupon.getId());
                cu.setBookingId(booking.getId());
                cu.setCustomerId(customer.getId());
                cu.setDiscountApplied(discount);
                couponUsageRepo.save(cu);
            }
        }

        BookingOtpEntity otp = new BookingOtpEntity();
        otp.setId(UUID.randomUUID().toString());
        otp.setBookingId(booking.getId());
        otp.setOtpCode(String.format("%04d", 1000 + new Random().nextInt(9000)));
        otp.setGeneratedAt(Instant.now());
        otpRepo.save(otp);

        assignBestProviderInternal(booking, cmd.preferredProviderId(), userId, "AUTO");

        notificationService.notifyUser(
                userId,
                "Booking " + booking.getBookingNumber() + " created",
                booking.getServiceName() + " scheduled for " + booking.getScheduledDate() + " (" + booking.getSlotLabel() + ").",
                "BOOKING",
                booking.getId()
        );
        auditService.log(userId, "CUSTOMER", "CREATE_BOOKING", "BOOKING", booking.getId(), "Created " + booking.getBookingNumber());

        return toDetailDto(bookingRepo.findById(booking.getId()).orElseThrow());
    }

    @Transactional
    public void assignBestProviderInternal(BookingEntity booking, String preferredProviderId, String actorUserId, String mode) {
        ProviderEntity chosen = null;
        double matchScore = 90.0;

        if (preferredProviderId != null && !preferredProviderId.isBlank()) {
            Optional<ProviderEntity> pref = providerRepo.findById(preferredProviderId);
            if (pref.isPresent() && "APPROVED".equalsIgnoreCase(pref.get().getVerificationStatus())) {
                chosen = pref.get();
            }
        }
        if (chosen == null) {
            Optional<AutoDispatchService.RankedCandidate> best = dispatchService.findBestCandidate(booking);
            if (best.isPresent()) {
                chosen = best.get().provider();
                matchScore = best.get().score();
            }
        }

        if (chosen != null) {
            booking.setProviderId(chosen.getId());
            String from = booking.getStatus();
            booking.setStatus(BookingStatus.PROVIDER_ASSIGNED.name());
            booking.setUpdatedAt(Instant.now());
            bookingRepo.save(booking);

            chosen.setTotalOffers(chosen.getTotalOffers() + 1);
            providerRepo.save(chosen);

            BookingAssignmentEntity assignment = new BookingAssignmentEntity();
            assignment.setId(UUID.randomUUID().toString());
            assignment.setBookingId(booking.getId());
            assignment.setProviderId(chosen.getId());
            assignment.setAssignmentMode(mode);
            assignment.setMatchScore(BigDecimal.valueOf(matchScore));
            assignment.setStatus("OFFERED");
            assignment.setAssignedByUserId(actorUserId);
            assignmentRepo.save(assignment);

            recordStatus(booking.getId(), from, BookingStatus.PROVIDER_ASSIGNED.name(), actorUserId, "SYSTEM",
                    "Assigned to " + chosen.getBusinessName());

            notificationService.notifyUser(
                    chosen.getUserId(),
                    "New job offer: " + booking.getServiceName(),
                    "Booking " + booking.getBookingNumber() + " in " + booking.getCity() + " (" + booking.getSlotLabel() + ")",
                    "BOOKING",
                    booking.getId()
            );
        } else {
            String from = booking.getStatus();
            booking.setStatus(BookingStatus.AWAITING_PROVIDER.name());
            booking.setUpdatedAt(Instant.now());
            bookingRepo.save(booking);
            recordStatus(booking.getId(), from, BookingStatus.AWAITING_PROVIDER.name(), actorUserId, "SYSTEM",
                    "Awaiting available provider in " + booking.getCity());
        }
    }

    public List<Map<String, Object>> listBookingsForCurrentUser() {
        String userId = SecurityUtils.currentUserId();
        if (SecurityUtils.hasRole("ADMIN")) {
            return bookingRepo.findAllByOrderByCreatedAtDesc().stream().map(this::toSummaryDto).toList();
        }
        if (SecurityUtils.hasRole("PROVIDER")) {
            ProviderEntity provider = providerRepo.findByUserId(userId)
                    .orElseThrow(() -> new NoSuchElementException("Provider profile not found"));
            return bookingRepo.findByProviderIdOrderByCreatedAtDesc(provider.getId()).stream().map(this::toSummaryDto).toList();
        }
        CustomerEntity customer = customerRepo.findByUserId(userId)
                .orElseThrow(() -> new NoSuchElementException("Customer profile not found"));
        return bookingRepo.findByCustomerIdOrderByCreatedAtDesc(customer.getId()).stream().map(this::toSummaryDto).toList();
    }

    public Map<String, Object> getBookingDetail(String id) {
        BookingEntity booking = bookingRepo.findById(id)
                .or(() -> bookingRepo.findByBookingNumber(id))
                .orElseThrow(() -> new NoSuchElementException("Booking not found"));
        authorizeBookingAccess(booking);
        return toDetailDto(booking);
    }

    @Transactional
    public Map<String, Object> updateStatus(String id, String rawTargetStatus, String reason) {
        BookingEntity booking = bookingRepo.findById(id)
                .orElseThrow(() -> new NoSuchElementException("Booking not found"));
        authorizeBookingAccess(booking);

        BookingStatus from = stateMachine.parse(booking.getStatus());
        BookingStatus to = stateMachine.parse(rawTargetStatus);
        stateMachine.validateTransition(from, to);

        String actorId = SecurityUtils.currentUserId();
        String actorRole = SecurityUtils.currentRole();

        if (to == BookingStatus.IN_PROGRESS && !SecurityUtils.hasRole("ADMIN")) {
            BookingOtpEntity otp = otpRepo.findByBookingId(booking.getId()).orElse(null);
            if (otp != null && !otp.isVerified()) {
                throw new IllegalStateException("Work start OTP must be verified before starting job");
            }
        }

        booking.setStatus(to.name());
        booking.setUpdatedAt(Instant.now());
        if (to == BookingStatus.CANCELLED) {
            booking.setCancellationReason(reason == null ? "Cancelled by user" : reason);
            checkCancellationFraud(actorId, booking);
        }
        if (to == BookingStatus.COMPLETED) {
            onBookingCompleted(booking);
        }
        bookingRepo.save(booking);
        recordStatus(booking.getId(), from.name(), to.name(), actorId, actorRole, reason);

        customerRepo.findById(booking.getCustomerId()).ifPresent(c -> notificationService.notifyUser(
                c.getUserId(),
                "Booking " + booking.getBookingNumber() + ": " + to.name().replace('_', ' '),
                "Your " + booking.getServiceName() + " status is now " + to.name().replace('_', ' '),
                "BOOKING",
                booking.getId()
        ));

        return toDetailDto(booking);
    }

    @Transactional
    public Map<String, Object> cancelBooking(String id, String reason) {
        return updateStatus(id, BookingStatus.CANCELLED.name(), reason == null ? "Customer requested cancellation" : reason);
    }

    @Transactional
    public Map<String, Object> rescheduleBooking(String id, String scheduledDate, String slotLabel) {
        BookingEntity booking = bookingRepo.findById(id)
                .orElseThrow(() -> new NoSuchElementException("Booking not found"));
        authorizeBookingAccess(booking);
        BookingStatus st = stateMachine.parse(booking.getStatus());
        if (Set.of(BookingStatus.COMPLETED, BookingStatus.CANCELLED, BookingStatus.REFUNDED).contains(st)) {
            throw new IllegalStateException("Cannot reschedule booking in status " + st);
        }
        booking.setScheduledDate(scheduledDate);
        booking.setSlotLabel(slotLabel);
        booking.setUpdatedAt(Instant.now());
        bookingRepo.save(booking);
        recordStatus(booking.getId(), booking.getStatus(), booking.getStatus(), SecurityUtils.currentUserId(),
                SecurityUtils.currentRole(), "Rescheduled to " + scheduledDate + " " + slotLabel);
        return toDetailDto(booking);
    }

    @Transactional
    public Map<String, Object> verifyWorkStartOtp(String bookingId, String otpInput) {
        BookingEntity booking = bookingRepo.findById(bookingId)
                .orElseThrow(() -> new NoSuchElementException("Booking not found"));
        authorizeBookingAccess(booking);

        BookingOtpEntity otp = otpRepo.findByBookingId(booking.getId())
                .orElseThrow(() -> new NoSuchElementException("OTP not generated for booking"));

        if (!otp.getOtpCode().equals(otpInput == null ? "" : otpInput.trim())) {
            otp.setAttempts(otp.getAttempts() + 1);
            otpRepo.save(otp);
            throw new IllegalArgumentException("Invalid work-start OTP");
        }
        otp.setVerified(true);
        otp.setVerifiedAt(Instant.now());
        otpRepo.save(otp);

        BookingStatus from = stateMachine.parse(booking.getStatus());
        if (stateMachine.canTransition(from, BookingStatus.IN_PROGRESS)) {
            booking.setStatus(BookingStatus.IN_PROGRESS.name());
            booking.setUpdatedAt(Instant.now());
            bookingRepo.save(booking);
            recordStatus(booking.getId(), from.name(), BookingStatus.IN_PROGRESS.name(),
                    SecurityUtils.currentUserId(), SecurityUtils.currentRole(), "Work-start OTP verified");
        }
        return toDetailDto(booking);
    }

    @Transactional
    public BookingPhotoEntity addPhoto(String bookingId, String photoType, String fileName, String storageKey, String caption) {
        BookingEntity booking = bookingRepo.findById(bookingId)
                .orElseThrow(() -> new NoSuchElementException("Booking not found"));
        authorizeBookingAccess(booking);

        BookingPhotoEntity photo = new BookingPhotoEntity();
        photo.setId(UUID.randomUUID().toString());
        photo.setBookingId(booking.getId());
        photo.setPhotoType(photoType == null ? "BEFORE" : photoType.toUpperCase());
        photo.setFileName(fileName);
        photo.setStorageKey(storageKey);
        photo.setCaption(caption);
        photo.setUploadedByUserId(SecurityUtils.currentUserId());
        return photoRepo.save(photo);
    }

    private void onBookingCompleted(BookingEntity booking) {
        serviceRepo.findById(booking.getServiceId()).ifPresent(svc -> {
            booking.setWarrantyExpiresAt(Instant.now().plus(svc.getWarrantyDays(), ChronoUnit.DAYS));
        });
        if (booking.getProviderId() != null) {
            providerRepo.findById(booking.getProviderId()).ifPresent(p -> {
                p.setCompletedJobs(p.getCompletedJobs() + 1);
                p.setUpdatedAt(Instant.now());
                providerRepo.save(p);

                if (earningRepo.findByBookingId(booking.getId()).isEmpty()) {
                    BigDecimal pct = auditService.getDecimalSetting("platform.commission_percent", new BigDecimal("15"));
                    BigDecimal gross = booking.getTotalAmount();
                    BigDecimal commission = gross.multiply(pct).divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
                    BigDecimal net = gross.subtract(commission).setScale(2, RoundingMode.HALF_UP);

                    ProviderEarningDemoEntity e = new ProviderEarningDemoEntity();
                    e.setId(UUID.randomUUID().toString());
                    e.setProviderId(p.getId());
                    e.setBookingId(booking.getId());
                    e.setGrossAmount(gross);
                    e.setCommissionPercent(pct);
                    e.setCommissionAmount(commission);
                    e.setNetAmount(net);
                    e.setPayoutStatus("PENDING");
                    earningRepo.save(e);
                }
            });
        }
        loyaltyRepo.findByCustomerId(booking.getCustomerId()).ifPresent(lp -> {
            int earned = Math.max(10, booking.getTotalAmount().intValue() / 20);
            lp.setPointsBalance(lp.getPointsBalance() + earned);
            lp.setLifetimeEarned(lp.getLifetimeEarned() + earned);
            lp.setUpdatedAt(Instant.now());
            loyaltyRepo.save(lp);

            LoyaltyTransactionEntity tx = new LoyaltyTransactionEntity();
            tx.setId(UUID.randomUUID().toString());
            tx.setCustomerId(booking.getCustomerId());
            tx.setPointsDelta(earned);
            tx.setReason("Completed booking " + booking.getBookingNumber());
            tx.setReferenceId(booking.getId());
            loyaltyTxRepo.save(tx);
        });
    }

    private void checkCancellationFraud(String actorUserId, BookingEntity booking) {
        if (SecurityUtils.hasRole("CUSTOMER")) {
            long cancelledCount = bookingRepo.findByCustomerIdOrderByCreatedAtDesc(booking.getCustomerId()).stream()
                    .filter(b -> "CANCELLED".equals(b.getStatus()))
                    .count();
            if (cancelledCount >= 3) {
                auditService.flagFraud(actorUserId, "HIGH_CANCELLATION_RATE", "MEDIUM",
                        "Customer reached " + (cancelledCount + 1) + " cancellations");
            }
        }
    }

    public void recordStatus(String bookingId, String from, String to, String actorId, String role, String reason) {
        BookingStatusHistoryEntity h = new BookingStatusHistoryEntity();
        h.setId(UUID.randomUUID().toString());
        h.setBookingId(bookingId);
        h.setFromStatus(from);
        h.setToStatus(to);
        h.setChangedByUserId(actorId);
        h.setActorRole(role);
        h.setReason(reason);
        historyRepo.save(h);
    }

    public void authorizeBookingAccess(BookingEntity booking) {
        if (SecurityUtils.hasRole("ADMIN")) return;
        String userId = SecurityUtils.currentUserId();
        boolean isCustomer = customerRepo.findByUserId(userId)
                .map(c -> c.getId().equals(booking.getCustomerId()))
                .orElse(false);
        boolean isProvider = providerRepo.findByUserId(userId)
                .map(p -> p.getId().equals(booking.getProviderId()))
                .orElse(false);
        if (!isCustomer && !isProvider) {
            throw new AccessDeniedException("You do not have access to this booking");
        }
    }

    public Map<String, Object> toSummaryDto(BookingEntity b) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", b.getId());
        m.put("bookingNumber", b.getBookingNumber());
        m.put("clientBookingId", b.getClientBookingId());
        m.put("customerId", b.getCustomerId());
        m.put("providerId", b.getProviderId());
        m.put("serviceId", b.getServiceId());
        m.put("categoryId", b.getCategoryId());
        m.put("serviceName", b.getServiceName());
        m.put("categoryName", b.getCategoryName());
        m.put("city", b.getCity());
        m.put("address", b.getAddressSnapshot());
        m.put("latitude", b.getLatitude());
        m.put("longitude", b.getLongitude());
        m.put("scheduledDate", b.getScheduledDate());
        m.put("slot", b.getSlotLabel());
        m.put("instructions", b.getInstructions());
        m.put("bookingType", b.getBookingType());
        m.put("recurrencePattern", b.getRecurrencePattern());
        m.put("emergency", b.isEmergency());
        m.put("baseAmount", b.getBaseAmount());
        m.put("surchargeAmount", b.getSurchargeAmount());
        m.put("discountAmount", b.getDiscountAmount());
        m.put("taxAmount", b.getTaxAmount());
        m.put("price", b.getTotalAmount());
        m.put("totalAmount", b.getTotalAmount());
        m.put("couponCode", b.getCouponCode());
        m.put("status", b.getStatus());
        m.put("syncStatus", b.getSyncStatus());
        m.put("warrantyExpiresAt", b.getWarrantyExpiresAt());
        m.put("createdAt", b.getCreatedAt());
        m.put("updatedAt", b.getUpdatedAt());

        if (b.getProviderId() != null) {
            providerRepo.findById(b.getProviderId()).ifPresent(p -> {
                m.put("providerName", p.getBusinessName());
                m.put("providerRating", p.getRatingAvg());
                m.put("providerVerified", p.isVerifiedBadge());
            });
        }
        customerRepo.findById(b.getCustomerId())
                .flatMap(c -> userRepo.findById(c.getUserId()))
                .ifPresent(u -> m.put("customerName", u.getFullName()));
        return m;
    }

    public Map<String, Object> toDetailDto(BookingEntity b) {
        Map<String, Object> m = toSummaryDto(b);
        m.put("statusHistory", historyRepo.findByBookingIdOrderByCreatedAtAsc(b.getId()));
        m.put("photos", photoRepo.findByBookingIdOrderByCreatedAtAsc(b.getId()));
        m.put("assignments", assignmentRepo.findByBookingIdOrderByCreatedAtDesc(b.getId()));
        otpRepo.findByBookingId(b.getId()).ifPresent(otp -> {
            boolean showOtp = SecurityUtils.hasRole("ADMIN") || SecurityUtils.hasRole("CUSTOMER");
            m.put("workStartOtpVerified", otp.isVerified());
            if (showOtp) {
                m.put("workStartOtp", otp.getOtpCode());
            }
        });
        return m;
    }

    private ServiceItemEntity resolveService(String serviceId, String serviceName) {
        if (serviceId != null && !serviceId.isBlank()) {
            Optional<ServiceItemEntity> byId = serviceRepo.findById(serviceId)
                    .or(() -> serviceRepo.findBySlug(serviceId));
            if (byId.isPresent()) return byId.get();
        }
        if (serviceName != null && !serviceName.isBlank()) {
            return serviceRepo.findAll().stream()
                    .filter(s -> s.getName().equalsIgnoreCase(serviceName.trim()))
                    .findFirst()
                    .orElseThrow(() -> new NoSuchElementException("Service not found: " + serviceName));
        }
        throw new IllegalArgumentException("serviceId or serviceName is required");
    }
}
