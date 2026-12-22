package in.servia.app.refund.service;

import in.servia.app.audit.service.AuditService;
import in.servia.app.booking.entity.BookingEntity;
import in.servia.app.booking.repository.BookingRepository;
import in.servia.app.booking.service.BookingService;
import in.servia.app.booking.state.BookingStateMachine;
import in.servia.app.booking.state.BookingStatus;
import in.servia.app.customer.entity.CustomerEntity;
import in.servia.app.customer.repository.CustomerRepository;
import in.servia.app.notification.service.NotificationService;
import in.servia.app.payment.entity.DemoPaymentEntity;
import in.servia.app.payment.repository.DemoPaymentRepository;
import in.servia.app.refund.entity.DemoRefundEntity;
import in.servia.app.refund.repository.DemoRefundRepository;
import in.servia.app.security.SecurityUtils;
import in.servia.app.wallet.service.WalletService;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;
import java.util.NoSuchElementException;
import java.util.UUID;

@Service
public class RefundService {

    private final DemoRefundRepository refundRepo;
    private final DemoPaymentRepository paymentRepo;
    private final BookingRepository bookingRepo;
    private final CustomerRepository customerRepo;
    private final BookingStateMachine stateMachine;
    private final BookingService bookingService;
    private final WalletService walletService;
    private final NotificationService notificationService;
    private final AuditService auditService;

    public RefundService(
            DemoRefundRepository refundRepo,
            DemoPaymentRepository paymentRepo,
            BookingRepository bookingRepo,
            CustomerRepository customerRepo,
            BookingStateMachine stateMachine,
            BookingService bookingService,
            WalletService walletService,
            NotificationService notificationService,
            AuditService auditService) {
        this.refundRepo = refundRepo;
        this.paymentRepo = paymentRepo;
        this.bookingRepo = bookingRepo;
        this.customerRepo = customerRepo;
        this.stateMachine = stateMachine;
        this.bookingService = bookingService;
        this.walletService = walletService;
        this.notificationService = notificationService;
        this.auditService = auditService;
    }

    @Transactional
    public DemoRefundEntity requestRefund(String bookingId, String reason) {
        String userId = SecurityUtils.currentUserId();
        BookingEntity booking = bookingRepo.findById(bookingId)
                .orElseThrow(() -> new NoSuchElementException("Booking not found"));
        bookingService.authorizeBookingAccess(booking);

        DemoPaymentEntity payment = paymentRepo.findByBookingIdOrderByCreatedAtDesc(bookingId).stream()
                .filter(p -> "SUCCESS_DEMO".equals(p.getStatus()))
                .findFirst()
                .orElseThrow(() -> new IllegalStateException("No successful demo payment found for refund"));

        CustomerEntity customer = customerRepo.findById(booking.getCustomerId()).orElseThrow();
        BookingStatus from = stateMachine.parse(booking.getStatus());
        if (stateMachine.canTransition(from, BookingStatus.REFUND_PENDING)) {
            booking.setStatus(BookingStatus.REFUND_PENDING.name());
            booking.setUpdatedAt(Instant.now());
            bookingRepo.save(booking);
            bookingService.recordStatus(booking.getId(), from.name(), BookingStatus.REFUND_PENDING.name(), userId, "CUSTOMER", reason);
        }

        DemoRefundEntity refund = new DemoRefundEntity();
        refund.setId(UUID.randomUUID().toString());
        refund.setPaymentId(payment.getId());
        refund.setBookingId(booking.getId());
        refund.setCustomerId(customer.getId());
        refund.setAmount(payment.getAmount());
        refund.setReason(reason == null || reason.isBlank() ? "Customer requested demo refund" : reason);
        refund.setStatus("REQUESTED");
        refund = refundRepo.save(refund);

        if (refundRepo.findByCustomerIdOrderByCreatedAtDesc(customer.getId()).size() >= 3) {
            auditService.flagFraud(userId, "REPEATED_REFUND_REQUESTS", "HIGH",
                    "Multiple refund requests submitted by customer " + customer.getId());
        }
        auditService.log(userId, "CUSTOMER", "REQUEST_DEMO_REFUND", "REFUND", refund.getId(), "Requested INR " + refund.getAmount());
        return refund;
    }

    @Transactional
    public DemoRefundEntity reviewRefund(String refundId, boolean approve, String adminNotes) {
        String adminId = SecurityUtils.currentUserId();
        DemoRefundEntity refund = refundRepo.findById(refundId)
                .orElseThrow(() -> new NoSuchElementException("Refund request not found"));

        refund.setReviewedByUserId(adminId);
        refund.setAdminNotes(adminNotes);
        refund.setUpdatedAt(Instant.now());

        BookingEntity booking = bookingRepo.findById(refund.getBookingId()).orElseThrow();
        CustomerEntity customer = customerRepo.findById(refund.getCustomerId()).orElseThrow();

        if (approve) {
            refund.setStatus("PROCESSED_DEMO");
            DemoPaymentEntity payment = paymentRepo.findById(refund.getPaymentId()).orElseThrow();
            payment.setStatus("REFUNDED_DEMO");
            payment.setUpdatedAt(Instant.now());
            paymentRepo.save(payment);

            walletService.credit(customer.getUserId(), refund.getAmount(),
                    "Demo refund for " + booking.getBookingNumber(), refund.getId());

            String prev = booking.getStatus();
            booking.setStatus(BookingStatus.REFUNDED.name());
            booking.setUpdatedAt(Instant.now());
            bookingRepo.save(booking);
            bookingService.recordStatus(booking.getId(), prev, BookingStatus.REFUNDED.name(), adminId, "ADMIN", adminNotes);

            notificationService.notifyUser(customer.getUserId(), "Demo Refund Approved",
                    "INR " + refund.getAmount() + " credited to your Demo Wallet.", "BOOKING", booking.getId());
        } else {
            refund.setStatus("REJECTED_DEMO");
            notificationService.notifyUser(customer.getUserId(), "Demo Refund Rejected",
                    adminNotes == null ? "Your refund request was declined." : adminNotes, "BOOKING", booking.getId());
        }

        auditService.log(adminId, "ADMIN", approve ? "APPROVE_DEMO_REFUND" : "REJECT_DEMO_REFUND", "REFUND", refund.getId(), adminNotes);
        return refundRepo.save(refund);
    }

    public List<DemoRefundEntity> listForCurrentUser() {
        if (SecurityUtils.hasRole("ADMIN")) {
            return refundRepo.findAllByOrderByCreatedAtDesc();
        }
        CustomerEntity c = customerRepo.findByUserId(SecurityUtils.currentUserId())
                .orElseThrow(() -> new NoSuchElementException("Customer profile not found"));
        return refundRepo.findByCustomerIdOrderByCreatedAtDesc(c.getId());
    }
}
