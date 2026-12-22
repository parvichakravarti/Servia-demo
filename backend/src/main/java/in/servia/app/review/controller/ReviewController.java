package in.servia.app.review.controller;

import in.servia.app.booking.entity.BookingEntity;
import in.servia.app.booking.repository.BookingRepository;
import in.servia.app.catalog.service.entity.ServiceItemEntity;
import in.servia.app.catalog.service.repository.ServiceItemRepository;
import in.servia.app.customer.entity.CustomerEntity;
import in.servia.app.customer.repository.CustomerRepository;
import in.servia.app.provider.entity.ProviderEntity;
import in.servia.app.provider.repository.ProviderRepository;
import in.servia.app.review.entity.ReviewEntity;
import in.servia.app.review.repository.ReviewRepository;
import in.servia.app.security.SecurityUtils;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.List;
import java.util.Map;
import java.util.NoSuchElementException;
import java.util.UUID;

@RestController
@RequestMapping("/api/reviews")
public class ReviewController {

    private final ReviewRepository reviewRepo;
    private final BookingRepository bookingRepo;
    private final CustomerRepository customerRepo;
    private final ServiceItemRepository serviceRepo;
    private final ProviderRepository providerRepo;

    public ReviewController(
            ReviewRepository reviewRepo,
            BookingRepository bookingRepo,
            CustomerRepository customerRepo,
            ServiceItemRepository serviceRepo,
            ProviderRepository providerRepo) {
        this.reviewRepo = reviewRepo;
        this.bookingRepo = bookingRepo;
        this.customerRepo = customerRepo;
        this.serviceRepo = serviceRepo;
        this.providerRepo = providerRepo;
    }

    public record ReviewRequest(@NotBlank String bookingId, @Min(1) @Max(5) int rating, String comment, String photoUrl) {}

    @GetMapping("/service/{serviceId}")
    public List<ReviewEntity> forService(@PathVariable String serviceId) {
        return reviewRepo.findByServiceIdAndModerationStatusOrderByCreatedAtDesc(serviceId, "PUBLISHED");
    }

    @GetMapping("/my")
    public List<ReviewEntity> myReviews() {
        CustomerEntity customer = customerRepo.findByUserId(SecurityUtils.currentUserId())
                .orElseThrow(() -> new NoSuchElementException("Customer profile not found"));
        return reviewRepo.findByCustomerIdOrderByCreatedAtDesc(customer.getId());
    }

    @PostMapping
    public ReviewEntity create(@Valid @RequestBody ReviewRequest req) {
        String userId = SecurityUtils.currentUserId();
        CustomerEntity customer = customerRepo.findByUserId(userId)
                .orElseThrow(() -> new IllegalStateException("Customer profile required"));
        BookingEntity booking = bookingRepo.findById(req.bookingId())
                .orElseThrow(() -> new NoSuchElementException("Booking not found"));
        if (!booking.getCustomerId().equals(customer.getId())) {
            throw new IllegalArgumentException("Cannot review another customer's booking");
        }
        if (reviewRepo.findByBookingId(booking.getId()).isPresent()) {
            throw new IllegalStateException("Review already submitted for this booking");
        }

        ReviewEntity r = new ReviewEntity();
        r.setId(UUID.randomUUID().toString());
        r.setBookingId(booking.getId());
        r.setServiceId(booking.getServiceId());
        r.setCustomerId(customer.getId());
        r.setProviderId(booking.getProviderId());
        r.setRating(req.rating());
        r.setComment(req.comment());
        r.setPhotoUrl(req.photoUrl());
        r = reviewRepo.save(r);

        updateAverages(booking.getServiceId(), booking.getProviderId());
        return r;
    }

    @PostMapping("/{id}/report")
    public ReviewEntity report(@PathVariable String id, @RequestBody Map<String, String> body) {
        ReviewEntity r = reviewRepo.findById(id)
                .orElseThrow(() -> new NoSuchElementException("Review not found"));
        r.setReported(true);
        r.setReportReason(body.getOrDefault("reason", "Flagged by user"));
        r.setModerationStatus("FLAGGED");
        return reviewRepo.save(r);
    }

    private void updateAverages(String serviceId, String providerId) {
        List<ReviewEntity> svcReviews = reviewRepo.findByServiceIdAndModerationStatusOrderByCreatedAtDesc(serviceId, "PUBLISHED");
        if (!svcReviews.isEmpty()) {
            double avg = svcReviews.stream().mapToInt(ReviewEntity::getRating).average().orElse(4.8);
            ServiceItemEntity svc = serviceRepo.findById(serviceId).orElse(null);
            if (svc != null) {
                svc.setRatingAvg(BigDecimal.valueOf(avg).setScale(2, RoundingMode.HALF_UP));
                svc.setReviewCount(svcReviews.size());
                serviceRepo.save(svc);
            }
        }
        if (providerId != null) {
            List<ReviewEntity> provReviews = reviewRepo.findByProviderIdAndModerationStatusOrderByCreatedAtDesc(providerId, "PUBLISHED");
            if (!provReviews.isEmpty()) {
                double avg = provReviews.stream().mapToInt(ReviewEntity::getRating).average().orElse(4.8);
                ProviderEntity p = providerRepo.findById(providerId).orElse(null);
                if (p != null) {
                    p.setRatingAvg(BigDecimal.valueOf(avg).setScale(2, RoundingMode.HALF_UP));
                    p.setTotalReviews(provReviews.size());
                    providerRepo.save(p);
                }
            }
        }
    }
}
