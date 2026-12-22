package in.servia.app.booking.controller;

import in.servia.app.booking.entity.BookingPhotoEntity;
import in.servia.app.booking.service.BookingService;
import in.servia.app.booking.service.BookingService.CreateBookingCommand;
import in.servia.app.security.SecurityUtils;
import in.servia.app.storage.service.FileStorageService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/bookings")
public class BookingController {

    private final BookingService bookingService;
    private final FileStorageService storageService;

    public BookingController(BookingService bookingService, FileStorageService storageService) {
        this.bookingService = bookingService;
        this.storageService = storageService;
    }

    public record StatusRequest(@NotBlank String status, String reason) {}
    public record RescheduleRequest(@NotBlank String scheduledDate, @NotBlank String slotLabel) {}
    public record OtpRequest(@NotBlank String otp) {}

    @PostMapping
    public Map<String, Object> create(@RequestBody CreateBookingCommand cmd) {
        return bookingService.createBooking(SecurityUtils.currentUserId(), cmd);
    }

    @GetMapping
    public List<Map<String, Object>> list() {
        return bookingService.listBookingsForCurrentUser();
    }

    @GetMapping("/{id}")
    public Map<String, Object> detail(@PathVariable String id) {
        return bookingService.getBookingDetail(id);
    }

    @PatchMapping("/{id}/status")
    public Map<String, Object> updateStatus(@PathVariable String id, @Valid @RequestBody StatusRequest req) {
        return bookingService.updateStatus(id, req.status(), req.reason());
    }

    @PostMapping("/{id}/cancel")
    public Map<String, Object> cancel(@PathVariable String id, @RequestBody(required = false) Map<String, String> body) {
        String reason = body == null ? null : body.get("reason");
        return bookingService.cancelBooking(id, reason);
    }

    @PostMapping("/{id}/reschedule")
    public Map<String, Object> reschedule(@PathVariable String id, @Valid @RequestBody RescheduleRequest req) {
        return bookingService.rescheduleBooking(id, req.scheduledDate(), req.slotLabel());
    }

    @PostMapping("/{id}/verify-otp")
    public Map<String, Object> verifyOtp(@PathVariable String id, @Valid @RequestBody OtpRequest req) {
        return bookingService.verifyWorkStartOtp(id, req.otp());
    }

    @PostMapping("/{id}/photos")
    public BookingPhotoEntity uploadPhoto(
            @PathVariable String id,
            @RequestParam(defaultValue = "BEFORE") String photoType,
            @RequestParam(required = false) String caption,
            @RequestParam(required = false) MultipartFile file,
            @RequestParam(required = false) String fileName) throws IOException {
        FileStorageService.StoredFile stored = (file != null && !file.isEmpty())
                ? storageService.store("bookings", file)
                : storageService.storeDemoPlaceholder("bookings", fileName == null ? "demo_proof.txt" : fileName, "Servia demo proof photo placeholder");
        return bookingService.addPhoto(id, photoType, stored.originalFileName(), stored.storageKey(), caption);
    }
}
