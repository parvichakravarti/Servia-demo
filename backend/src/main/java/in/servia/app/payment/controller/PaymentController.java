package in.servia.app.payment.controller;

import in.servia.app.payment.entity.DemoInvoiceEntity;
import in.servia.app.payment.repository.DemoInvoiceRepository;
import in.servia.app.payment.service.PaymentService;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api")
public class PaymentController {

    private final PaymentService paymentService;
    private final DemoInvoiceRepository invoiceRepo;

    public PaymentController(PaymentService paymentService, DemoInvoiceRepository invoiceRepo) {
        this.paymentService = paymentService;
        this.invoiceRepo = invoiceRepo;
    }

    @PostMapping("/payments/demo")
    public Map<String, Object> pay(@RequestBody Map<String, Object> body) {
        String bookingId = String.valueOf(body.getOrDefault("bookingId", ""));
        String method = String.valueOf(body.getOrDefault("method", "DEMO_UPI"));
        String outcome = String.valueOf(body.getOrDefault("outcome", "SUCCESS"));
        String idempotencyKey = body.get("idempotencyKey") == null ? null : String.valueOf(body.get("idempotencyKey"));
        return paymentService.processDemoPayment(bookingId, method, outcome, idempotencyKey);
    }

    @PostMapping("/payments/{id}/retry")
    public Map<String, Object> retry(@PathVariable String id, @RequestBody(required = false) Map<String, Object> body) {
        String method = body == null || body.get("method") == null ? null : String.valueOf(body.get("method"));
        String outcome = body == null ? "SUCCESS" : String.valueOf(body.getOrDefault("outcome", "SUCCESS"));
        return paymentService.retryDemoPayment(id, method, outcome);
    }

    @GetMapping("/payments/history")
    public List<Map<String, Object>> history() {
        return paymentService.history();
    }

    @GetMapping("/invoices")
    public List<DemoInvoiceEntity> invoices() {
        return invoiceRepo.findAllByOrderByIssuedAtDesc();
    }

    @GetMapping("/invoices/{bookingId}")
    public DemoInvoiceEntity getInvoice(@PathVariable String bookingId) {
        return paymentService.getOrCreateInvoice(bookingId);
    }

    @GetMapping("/invoices/{bookingId}/pdf")
    public ResponseEntity<byte[]> downloadInvoicePdf(@PathVariable String bookingId) {
        byte[] pdf = paymentService.getInvoicePdf(bookingId);
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=\"servia-demo-invoice-" + bookingId + ".pdf\"")
                .contentType(MediaType.APPLICATION_PDF)
                .body(pdf);
    }
}
