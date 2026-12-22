package in.servia.app.tracking.controller;

import in.servia.app.booking.entity.BookingEntity;
import in.servia.app.booking.repository.BookingRepository;
import in.servia.app.booking.service.BookingService;
import in.servia.app.provider.entity.ProviderEntity;
import in.servia.app.provider.repository.ProviderRepository;
import org.springframework.web.bind.annotation.*;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.NoSuchElementException;

@RestController
@RequestMapping("/api/tracking")
public class TrackingController {

    private final BookingRepository bookingRepo;
    private final ProviderRepository providerRepo;
    private final BookingService bookingService;

    public TrackingController(BookingRepository bookingRepo, ProviderRepository providerRepo, BookingService bookingService) {
        this.bookingRepo = bookingRepo;
        this.providerRepo = providerRepo;
        this.bookingService = bookingService;
    }

    @GetMapping("/booking/{bookingId}")
    public Map<String, Object> track(@PathVariable String bookingId) {
        BookingEntity booking = bookingRepo.findById(bookingId)
                .orElseThrow(() -> new NoSuchElementException("Booking not found"));
        bookingService.authorizeBookingAccess(booking);

        ProviderEntity provider = booking.getProviderId() == null ? null :
                providerRepo.findById(booking.getProviderId()).orElse(null);

        double destLat = booking.getLatitude();
        double destLng = booking.getLongitude();
        double startLat = provider != null ? provider.getLatitude() : destLat + 0.018;
        double startLng = provider != null ? provider.getLongitude() : destLng - 0.015;

        // Deterministic gentle progression based on current second for demo tracking animation
        long sec = (Instant.now().getEpochSecond() % 60);
        double progress = switch (booking.getStatus()) {
            case "ON_THE_WAY" -> 0.35 + (sec / 100.0);
            case "IN_PROGRESS", "COMPLETED" -> 1.0;
            default -> 0.15;
        };
        progress = Math.min(1.0, progress);

        double currentLat = startLat + (destLat - startLat) * progress;
        double currentLng = startLng + (destLng - startLng) * progress;
        int etaMinutes = progress >= 1.0 ? 0 : Math.max(3, (int) Math.round((1.0 - progress) * 24));

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("bookingId", booking.getId());
        res.put("bookingNumber", booking.getBookingNumber());
        res.put("status", booking.getStatus());
        res.put("customerLatitude", destLat);
        res.put("customerLongitude", destLng);
        res.put("providerLatitude", currentLat);
        res.put("providerLongitude", currentLng);
        res.put("etaMinutes", etaMinutes);
        res.put("simulated", true);
        res.put("modeBanner", "DEMO SIMULATED TRACKING DATA");
        if (provider != null) {
            res.put("provider", Map.of(
                    "id", provider.getId(),
                    "businessName", provider.getBusinessName(),
                    "ratingAvg", provider.getRatingAvg(),
                    "verifiedBadge", provider.isVerifiedBadge(),
                    "completedJobs", provider.getCompletedJobs()
            ));
        }
        res.put("updatedAt", Instant.now().toString());
        return res;
    }
}
