package in.servia.app.sync.controller;

import com.fasterxml.jackson.databind.ObjectMapper;
import in.servia.app.address.service.AddressService;
import in.servia.app.booking.service.BookingService;
import in.servia.app.booking.service.BookingService.CreateBookingCommand;
import in.servia.app.security.SecurityUtils;
import in.servia.app.sync.entity.SyncReceiptEntity;
import in.servia.app.sync.repository.SyncReceiptRepository;
import org.springframework.web.bind.annotation.*;

import java.time.Instant;
import java.util.*;

@RestController
@RequestMapping("/api/sync")
public class SyncController {

    private final SyncReceiptRepository receiptRepo;
    private final BookingService bookingService;
    private final AddressService addressService;
    private final ObjectMapper objectMapper;

    public SyncController(
            SyncReceiptRepository receiptRepo,
            BookingService bookingService,
            AddressService addressService,
            ObjectMapper objectMapper) {
        this.receiptRepo = receiptRepo;
        this.bookingService = bookingService;
        this.addressService = addressService;
        this.objectMapper = objectMapper;
    }

    public record SyncItem(String clientEventId, String eventType, Map<String, Object> payload) {}
    public record SyncBatchRequest(List<SyncItem> events) {}

    @PostMapping("/batch")
    public Map<String, Object> batch(@RequestBody SyncBatchRequest req) {
        String userId = SecurityUtils.currentUserId();
        List<Map<String, Object>> results = new ArrayList<>();

        for (SyncItem item : (req.events() == null ? List.<SyncItem>of() : req.events())) {
            Optional<SyncReceiptEntity> existing = receiptRepo.findById(item.clientEventId());
            if (existing.isPresent()) {
                SyncReceiptEntity r = existing.get();
                results.add(Map.of(
                        "clientEventId", r.getClientEventId(),
                        "status", r.getStatus(),
                        "serverEntityId", r.getServerEntityId() == null ? "" : r.getServerEntityId(),
                        "message", r.getMessage() == null ? "Already processed (idempotent)" : r.getMessage()
                ));
                continue;
            }

            try {
                String entityId = processEvent(userId, item);
                SyncReceiptEntity receipt = new SyncReceiptEntity();
                receipt.setClientEventId(item.clientEventId());
                receipt.setUserId(userId);
                receipt.setEventType(item.eventType());
                receipt.setStatus("SYNCED");
                receipt.setServerEntityId(entityId);
                receipt.setMessage("Synchronized with server");
                receipt.setProcessedAt(Instant.now());
                receiptRepo.save(receipt);

                results.add(Map.of(
                        "clientEventId", item.clientEventId(),
                        "status", "SYNCED",
                        "serverEntityId", entityId,
                        "message", "Synchronized"
                ));
            } catch (IllegalStateException ex) {
                SyncReceiptEntity receipt = new SyncReceiptEntity();
                receipt.setClientEventId(item.clientEventId());
                receipt.setUserId(userId);
                receipt.setEventType(item.eventType());
                receipt.setStatus("CONFLICT");
                receipt.setMessage(ex.getMessage());
                receipt.setProcessedAt(Instant.now());
                receiptRepo.save(receipt);

                results.add(Map.of(
                        "clientEventId", item.clientEventId(),
                        "status", "CONFLICT",
                        "message", ex.getMessage()
                ));
            } catch (Exception ex) {
                results.add(Map.of(
                        "clientEventId", item.clientEventId(),
                        "status", "FAILED",
                        "message", ex.getMessage() == null ? "Sync failed" : ex.getMessage()
                ));
            }
        }

        return Map.of("results", results, "serverTime", Instant.now().toString());
    }

    private String processEvent(String userId, SyncItem item) {
        Map<String, Object> p = item.payload() == null ? Map.of() : item.payload();
        return switch (item.eventType()) {
            case "CREATE_BOOKING" -> {
                CreateBookingCommand cmd = new CreateBookingCommand(
                        str(p, "clientBookingId", str(p, "id", item.clientEventId())),
                        str(p, "serviceId", null),
                        str(p, "serviceName", str(p, "service_name", null)),
                        str(p, "addressId", null),
                        str(p, "address", str(p, "addressText", null)),
                        str(p, "city", "Gurgaon"),
                        dbl(p, "latitude"),
                        dbl(p, "longitude"),
                        str(p, "scheduledDate", java.time.LocalDate.now().toString()),
                        str(p, "slot", str(p, "slotLabel", "04:00 PM - 05:00 PM")),
                        str(p, "instructions", null),
                        str(p, "couponCode", null),
                        Boolean.TRUE.equals(p.get("emergency")),
                        str(p, "bookingType", "STANDARD"),
                        str(p, "recurrencePattern", null),
                        null
                );
                Map<String, Object> created = bookingService.createBooking(userId, cmd);
                yield String.valueOf(created.get("id"));
            }
            case "CANCEL_BOOKING" -> {
                String bookingId = str(p, "bookingId", str(p, "id", ""));
                bookingService.cancelBooking(bookingId, str(p, "reason", "Cancelled offline and synced"));
                yield bookingId;
            }
            case "SAVE_ADDRESS" -> {
                var saved = addressService.save(
                        userId,
                        null,
                        str(p, "label", "HOME"),
                        str(p, "line1", str(p, "address", "Saved Address")),
                        str(p, "line2", null),
                        str(p, "landmark", null),
                        str(p, "city", "Gurgaon"),
                        str(p, "postalCode", null),
                        dbl(p, "latitude"),
                        dbl(p, "longitude"),
                        str(p, "instructions", null),
                        Boolean.TRUE.equals(p.get("isDefault"))
                );
                yield saved.getId();
            }
            default -> throw new IllegalArgumentException("Unsupported sync event type: " + item.eventType());
        };
    }

    private String str(Map<String, Object> map, String key, String def) {
        Object val = map.get(key);
        return val == null ? def : String.valueOf(val);
    }

    private Double dbl(Map<String, Object> map, String key) {
        Object val = map.get(key);
        if (val instanceof Number n) return n.doubleValue();
        return null;
    }
}
