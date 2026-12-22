package in.servia.app.payment.service;

import in.servia.app.audit.service.AuditService;
import in.servia.app.booking.entity.BookingEntity;
import in.servia.app.booking.repository.BookingRepository;
import in.servia.app.booking.service.BookingService;
import in.servia.app.booking.state.BookingStateMachine;
import in.servia.app.booking.state.BookingStatus;
import in.servia.app.customer.entity.CustomerEntity;
import in.servia.app.customer.repository.CustomerRepository;
import in.servia.app.notification.service.NotificationService;
import in.servia.app.payment.entity.DemoInvoiceEntity;
import in.servia.app.payment.entity.DemoPaymentEntity;
import in.servia.app.payment.repository.DemoInvoiceRepository;
import in.servia.app.payment.repository.DemoPaymentRepository;
import in.servia.app.provider.entity.ProviderEntity;
import in.servia.app.provider.repository.ProviderRepository;
import in.servia.app.security.SecurityUtils;
import in.servia.app.user.repository.UserRepository;
import in.servia.app.wallet.service.WalletService;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.*;

@Service
public class PaymentService {

    private static final Set<String> ALLOWED_METHODS = Set.of(
            "DEMO_UPI", "DEMO_CARD", "DEMO_WALLET", "CASH_AFTER_SERVICE"
    );

    private final DemoPaymentRepository paymentRepo;
    private final DemoInvoiceRepository invoiceRepo;
    private final BookingRepository bookingRepo;
    private final CustomerRepository customerRepo;
    private final ProviderRepository providerRepo;
    private final UserRepository userRepo;
    private final WalletService walletService;
    private final BookingStateMachine stateMachine;
    private final BookingService bookingService;
    private final NotificationService notificationService;
    private final AuditService auditService;
    private final InvoicePdfService invoicePdfService;

    public PaymentService(
            DemoPaymentRepository paymentRepo,
            DemoInvoiceRepository invoiceRepo,
            BookingRepository bookingRepo,
            CustomerRepository customerRepo,
            ProviderRepository providerRepo,
            UserRepository userRepo,
            WalletService walletService,
            BookingStateMachine stateMachine,
            BookingService bookingService,
            NotificationService notificationService,
            AuditService auditService,
            InvoicePdfService invoicePdfService) {
        this.paymentRepo = paymentRepo;
        this.invoiceRepo = invoiceRepo;
        this.bookingRepo = bookingRepo;
        this.customerRepo = customerRepo;
        this.providerRepo = providerRepo;
        this.userRepo = userRepo;
        this.walletService = walletService;
        this.stateMachine = stateMachine;
        this.bookingService = bookingService;
        this.notificationService = notificationService;
        this.auditService = auditService;
        this.invoicePdfService = invoicePdfService;
    }

    @Transactional
    public Map<String, Object> processDemoPayment(String bookingId, String method, String outcome, String idempotencyKey) {
        String userId = SecurityUtils.currentUserId();
        CustomerEntity customer = customerRepo.findByUserId(userId)
                .orElseThrow(() -> new IllegalStateException("Customer profile required"));

        String normalizedMethod = (method == null ? "DEMO_UPI" : method.trim().toUpperCase());
        if (!ALLOWED_METHODS.contains(normalizedMethod)) {
            throw new IllegalArgumentException("Unsupported demo payment method: " + normalizedMethod);
        }

        String key = (idempotencyKey == null || idempotencyKey.isBlank()) ? UUID.randomUUID().toString() : idempotencyKey.trim();
        Optional<DemoPaymentEntity> existing = paymentRepo.findByIdempotencyKey(key);
        if (existing.isPresent()) {
            return paymentResponse(existing.get());
        }

        BookingEntity booking = bookingRepo.findById(bookingId)
                .orElseThrow(() -> new NoSuchElementException("Booking not found"));
        bookingService.authorizeBookingAccess(booking);

        DemoPaymentEntity p = new DemoPaymentEntity();
        p.setId(UUID.randomUUID().toString());
        p.setIdempotencyKey(key);
        p.setBookingId(booking.getId());
        p.setCustomerId(customer.getId());
        p.setMethod(normalizedMethod);
        p.setAmount(booking.getTotalAmount());
        p.setGatewayRef("rzp_demo_" + UUID.randomUUID().toString().substring(0, 12));
        p.setDemoMode(true);
        p.setRealMoneyCharged(false);

        boolean simulateFailure = "FAIL".equalsIgnoreCase(outcome) || "FAILURE".equalsIgnoreCase(outcome);
        if (simulateFailure) {
            p.setStatus("FAILED_DEMO");
            p.setFailureReason("Simulated test gateway decline (DEMO / TEST MODE)");
            paymentRepo.save(p);
            auditService.log(userId, "CUSTOMER", "DEMO_PAYMENT_FAILED", "PAYMENT", p.getId(), "Simulated failure for " + booking.getBookingNumber());
            return paymentResponse(p);
        }

        if ("DEMO_WALLET".equals(normalizedMethod)) {
            walletService.debit(userId, booking.getTotalAmount(), "Booking " + booking.getBookingNumber(), booking.getId());
        }

        p.setStatus("SUCCESS_DEMO");
        p.setUpdatedAt(Instant.now());
        paymentRepo.save(p);

        BookingStatus currentStatus = stateMachine.parse(booking.getStatus());
        if (currentStatus == BookingStatus.ACCEPTED || currentStatus == BookingStatus.PENDING || currentStatus == BookingStatus.PROVIDER_ASSIGNED) {
            booking.setStatus(BookingStatus.CONFIRMED.name());
            booking.setUpdatedAt(Instant.now());
            bookingRepo.save(booking);
            bookingService.recordStatus(booking.getId(), currentStatus.name(), BookingStatus.CONFIRMED.name(),
                    userId, "CUSTOMER", "Demo payment captured (" + normalizedMethod + ")");
        }

        ensureInvoiceForBooking(booking, p.getId());
        notificationService.notifyUser(
                userId,
                "Demo Payment Successful",
                "INR " + p.getAmount() + " recorded in DEMO / TEST MODE for " + booking.getBookingNumber(),
                "BOOKING",
                booking.getId()
        );
        auditService.log(userId, "CUSTOMER", "DEMO_PAYMENT_SUCCESS", "PAYMENT", p.getId(), "Paid INR " + p.getAmount());
        return paymentResponse(p);
    }

    @Transactional
    public Map<String, Object> retryDemoPayment(String paymentId, String method, String outcome) {
        DemoPaymentEntity old = paymentRepo.findById(paymentId)
                .orElseThrow(() -> new NoSuchElementException("Payment not found"));
        return processDemoPayment(old.getBookingId(), method != null ? method : old.getMethod(), outcome, UUID.randomUUID().toString());
    }

    public List<Map<String, Object>> history() {
        String userId = SecurityUtils.currentUserId();
        List<DemoPaymentEntity> list;
        if (SecurityUtils.hasRole("ADMIN")) {
            list = paymentRepo.findAllByOrderByCreatedAtDesc();
        } else {
            CustomerEntity c = customerRepo.findByUserId(userId)
                    .orElseThrow(() -> new NoSuchElementException("Customer profile not found"));
            list = paymentRepo.findByCustomerIdOrderByCreatedAtDesc(c.getId());
        }
        return list.stream().map(this::paymentResponse).toList();
    }

    public DemoInvoiceEntity getOrCreateInvoice(String bookingId) {
        BookingEntity booking = bookingRepo.findById(bookingId)
                .orElseThrow(() -> new NoSuchElementException("Booking not found"));
        bookingService.authorizeBookingAccess(booking);
        String latestPayId = paymentRepo.findByBookingIdOrderByCreatedAtDesc(bookingId).stream()
                .findFirst().map(DemoPaymentEntity::getId).orElse(null);
        return ensureInvoiceForBooking(booking, latestPayId);
    }

    public byte[] getInvoicePdf(String bookingId) {
        BookingEntity booking = bookingRepo.findById(bookingId)
                .orElseThrow(() -> new NoSuchElementException("Booking not found"));
        bookingService.authorizeBookingAccess(booking);
        DemoInvoiceEntity inv = getOrCreateInvoice(bookingId);
        return invoicePdfService.renderInvoicePdf(inv, booking.getBookingNumber(), booking.getAddressSnapshot());
    }

    private DemoInvoiceEntity ensureInvoiceForBooking(BookingEntity booking, String paymentId) {
        return invoiceRepo.findByBookingId(booking.getId()).orElseGet(() -> {
            String custName = customerRepo.findById(booking.getCustomerId())
                    .flatMap(c -> userRepo.findById(c.getUserId()))
                    .map(u -> u.getFullName())
                    .orElse("Customer");
            String provName = booking.getProviderId() == null ? "Assigned Partner" :
                    providerRepo.findById(booking.getProviderId())
                            .map(ProviderEntity::getBusinessName)
                            .orElse("Assigned Partner");
            BigDecimal taxRate = auditService.getDecimalSetting("invoice.tax_rate_percent", new BigDecimal("18"));

            DemoInvoiceEntity inv = new DemoInvoiceEntity();
            inv.setId(UUID.randomUUID().toString());
            inv.setInvoiceNumber("INV-DEMO-" + (100000 + new Random().nextInt(900000)));
            inv.setBookingId(booking.getId());
            inv.setPaymentId(paymentId);
            inv.setCustomerName(custName);
            inv.setProviderName(provName);
            inv.setServiceName(booking.getServiceName());
            inv.setSubtotalAmount(booking.getBaseAmount().add(booking.getSurchargeAmount()));
            inv.setDiscountAmount(booking.getDiscountAmount());
            inv.setTaxRatePercent(taxRate);
            inv.setTaxAmount(booking.getTaxAmount());
            inv.setTotalAmount(booking.getTotalAmount());
            inv.setDemoLabel("DEMO / TEST INVOICE - NO REAL CHARGE");
            inv.setIssuedAt(Instant.now());
            return invoiceRepo.save(inv);
        });
    }

    private Map<String, Object> paymentResponse(DemoPaymentEntity p) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", p.getId());
        m.put("paymentId", p.getId());
        m.put("bookingId", p.getBookingId());
        m.put("method", p.getMethod());
        m.put("amount", p.getAmount());
        m.put("status", p.getStatus());
        m.put("gatewayRef", p.getGatewayRef());
        m.put("gateway", "RAZORPAY_TEST_SIMULATION");
        m.put("failureReason", p.getFailureReason());
        m.put("demoMode", true);
        m.put("modeBanner", "DEMO / TEST MODE");
        m.put("realMoneyCharged", false);
        m.put("createdAt", p.getCreatedAt());
        return m;
    }
}
