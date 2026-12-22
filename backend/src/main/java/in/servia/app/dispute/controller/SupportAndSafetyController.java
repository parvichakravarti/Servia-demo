package in.servia.app.dispute.controller;

import in.servia.app.audit.service.AuditService;
import in.servia.app.customer.entity.CustomerEntity;
import in.servia.app.customer.repository.CustomerRepository;
import in.servia.app.dispute.entity.InsuranceClaimDemoEntity;
import in.servia.app.dispute.entity.SosAlertEntity;
import in.servia.app.dispute.entity.SupportMessageEntity;
import in.servia.app.dispute.entity.SupportTicketEntity;
import in.servia.app.dispute.repository.InsuranceClaimDemoRepository;
import in.servia.app.dispute.repository.SosAlertRepository;
import in.servia.app.dispute.repository.SupportMessageRepository;
import in.servia.app.dispute.repository.SupportTicketRepository;
import in.servia.app.security.SecurityUtils;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.*;

@RestController
@RequestMapping("/api")
public class SupportAndSafetyController {

    private final SupportTicketRepository ticketRepo;
    private final SupportMessageRepository msgRepo;
    private final SosAlertRepository sosRepo;
    private final InsuranceClaimDemoRepository claimRepo;
    private final CustomerRepository customerRepo;
    private final AuditService auditService;

    public SupportAndSafetyController(
            SupportTicketRepository ticketRepo,
            SupportMessageRepository msgRepo,
            SosAlertRepository sosRepo,
            InsuranceClaimDemoRepository claimRepo,
            CustomerRepository customerRepo,
            AuditService auditService) {
        this.ticketRepo = ticketRepo;
        this.msgRepo = msgRepo;
        this.sosRepo = sosRepo;
        this.claimRepo = claimRepo;
        this.customerRepo = customerRepo;
        this.auditService = auditService;
    }

    public record TicketRequest(@NotBlank String category, @NotBlank String subject, @NotBlank String description, String bookingId, String attachmentKey) {}
    public record TicketMessageRequest(@NotBlank String message) {}

    @GetMapping("/support/tickets")
    public List<SupportTicketEntity> myTickets() {
        if (SecurityUtils.hasRole("ADMIN")) {
            return ticketRepo.findAllByOrderByCreatedAtDesc();
        }
        return ticketRepo.findByUserIdOrderByCreatedAtDesc(SecurityUtils.currentUserId());
    }

    @PostMapping("/support/tickets")
    public SupportTicketEntity createTicket(@Valid @RequestBody TicketRequest req) {
        SupportTicketEntity t = new SupportTicketEntity();
        t.setId(UUID.randomUUID().toString());
        t.setTicketNumber("TKT-" + (10000 + new Random().nextInt(90000)));
        t.setUserId(SecurityUtils.currentUserId());
        t.setUserRole(SecurityUtils.currentRole());
        t.setBookingId(req.bookingId());
        t.setCategory(req.category());
        t.setSubject(req.subject());
        t.setDescription(req.description());
        t.setAttachmentKey(req.attachmentKey());
        t.setStatus("OPEN");
        t = ticketRepo.save(t);
        auditService.log(SecurityUtils.currentUserId(), SecurityUtils.currentRole(), "CREATE_TICKET", "SUPPORT_TICKET", t.getId(), t.getTicketNumber());
        return t;
    }

    @GetMapping("/support/tickets/{id}/messages")
    public List<SupportMessageEntity> ticketMessages(@PathVariable String id) {
        SupportTicketEntity t = ticketRepo.findById(id).orElseThrow(() -> new NoSuchElementException("Ticket not found"));
        if (!SecurityUtils.hasRole("ADMIN") && !t.getUserId().equals(SecurityUtils.currentUserId())) {
            throw new IllegalArgumentException("Unauthorized ticket access");
        }
        return msgRepo.findByTicketIdOrderByCreatedAtAsc(id);
    }

    @PostMapping("/support/tickets/{id}/messages")
    public SupportMessageEntity addTicketMessage(@PathVariable String id, @Valid @RequestBody TicketMessageRequest req) {
        SupportTicketEntity t = ticketRepo.findById(id).orElseThrow(() -> new NoSuchElementException("Ticket not found"));
        if (!SecurityUtils.hasRole("ADMIN") && !t.getUserId().equals(SecurityUtils.currentUserId())) {
            throw new IllegalArgumentException("Unauthorized ticket access");
        }
        SupportMessageEntity m = new SupportMessageEntity();
        m.setId(UUID.randomUUID().toString());
        m.setTicketId(id);
        m.setSenderUserId(SecurityUtils.currentUserId());
        m.setSenderRole(SecurityUtils.currentRole());
        m.setMessageText(req.message());
        t.setUpdatedAt(Instant.now());
        if (SecurityUtils.hasRole("ADMIN") && "OPEN".equals(t.getStatus())) {
            t.setStatus("IN_PROGRESS");
            t.setAssignedAdminId(SecurityUtils.currentUserId());
        }
        ticketRepo.save(t);
        return msgRepo.save(m);
    }

    @PostMapping("/safety/sos")
    public Map<String, Object> triggerSos(@RequestBody Map<String, Object> body) {
        SosAlertEntity alert = new SosAlertEntity();
        alert.setId(UUID.randomUUID().toString());
        alert.setUserId(SecurityUtils.currentUserId());
        alert.setUserRole(SecurityUtils.currentRole());
        alert.setBookingId(body.get("bookingId") == null ? null : String.valueOf(body.get("bookingId")));
        alert.setLatitude(body.get("latitude") instanceof Number n ? n.doubleValue() : 28.4946);
        alert.setLongitude(body.get("longitude") instanceof Number n ? n.doubleValue() : 77.0895);
        alert.setNotes(String.valueOf(body.getOrDefault("notes", "Emergency SOS triggered from app")));
        alert.setStatus("ACTIVE");
        alert = sosRepo.save(alert);
        auditService.log(SecurityUtils.currentUserId(), SecurityUtils.currentRole(), "TRIGGER_SOS", "SOS", alert.getId(), alert.getNotes());
        return Map.of(
                "alert", alert,
                "message", "SOS alert logged and escalated to Servia Safety Team (Demo Mode)."
        );
    }

    @GetMapping("/insurance/claims")
    public List<InsuranceClaimDemoEntity> myClaims() {
        if (SecurityUtils.hasRole("ADMIN")) {
            return claimRepo.findAllByOrderByCreatedAtDesc();
        }
        CustomerEntity c = customerRepo.findByUserId(SecurityUtils.currentUserId())
                .orElseThrow(() -> new NoSuchElementException("Customer profile not found"));
        return claimRepo.findByCustomerIdOrderByCreatedAtDesc(c.getId());
    }

    @PostMapping("/insurance/claims")
    public InsuranceClaimDemoEntity fileClaim(@RequestBody Map<String, Object> body) {
        CustomerEntity c = customerRepo.findByUserId(SecurityUtils.currentUserId())
                .orElseThrow(() -> new NoSuchElementException("Customer profile not found"));
        InsuranceClaimDemoEntity claim = new InsuranceClaimDemoEntity();
        claim.setId(UUID.randomUUID().toString());
        claim.setBookingId(String.valueOf(body.get("bookingId")));
        claim.setCustomerId(c.getId());
        claim.setClaimNumber("CLM-DEMO-" + (10000 + new Random().nextInt(90000)));
        claim.setIncidentSummary(String.valueOf(body.getOrDefault("incidentSummary", "Service damage claim")));
        claim.setClaimAmountDemo(new BigDecimal(String.valueOf(body.getOrDefault("claimAmount", "1500"))));
        claim.setStatus("SUBMITTED");
        return claimRepo.save(claim);
    }
}
