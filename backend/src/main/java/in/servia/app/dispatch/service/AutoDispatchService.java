package in.servia.app.dispatch.service;

import in.servia.app.booking.entity.BookingEntity;
import in.servia.app.booking.repository.BookingRepository;
import in.servia.app.provider.entity.ProviderEntity;
import in.servia.app.provider.entity.ProviderSkillEntity;
import in.servia.app.provider.repository.ProviderRepository;
import in.servia.app.provider.repository.ProviderSkillRepository;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.*;

@Service
public class AutoDispatchService {

    private final ProviderRepository providerRepo;
    private final ProviderSkillRepository skillRepo;
    private final BookingRepository bookingRepo;

    public AutoDispatchService(
            ProviderRepository providerRepo,
            ProviderSkillRepository skillRepo,
            BookingRepository bookingRepo) {
        this.providerRepo = providerRepo;
        this.skillRepo = skillRepo;
        this.bookingRepo = bookingRepo;
    }

    public record RankedCandidate(ProviderEntity provider, double score, double distanceKm, long activeWorkload) {}

    public List<RankedCandidate> rankCandidates(BookingEntity booking) {
        List<ProviderEntity> approvedOnline = providerRepo.findByVerificationStatusAndOnlineAvailableTrue("APPROVED");
        Set<String> categoryMatchedIds = new HashSet<>();
        skillRepo.findByCategoryId(booking.getCategoryId())
                .stream()
                .map(ProviderSkillEntity::getProviderId)
                .forEach(categoryMatchedIds::add);

        List<String> activeStatuses = List.of("PROVIDER_ASSIGNED", "ACCEPTED", "CONFIRMED", "ON_THE_WAY", "IN_PROGRESS");
        List<RankedCandidate> candidates = new ArrayList<>();

        for (ProviderEntity p : approvedOnline) {
            boolean cityMatches = p.getServiceCity().equalsIgnoreCase(booking.getCity());
            boolean skillMatches = categoryMatchedIds.contains(p.getId());
            if (!cityMatches && !skillMatches) {
                continue;
            }
            double distanceKm = haversineKm(booking.getLatitude(), booking.getLongitude(), p.getLatitude(), p.getLongitude());
            long workload = bookingRepo.countByProviderIdAndStatusIn(p.getId(), activeStatuses);

            // Weighted score (max ~100): skill(35) + city(20) + distance(20) + rating(15) + workload_bonus(10)
            double skillScore = skillMatches ? 35.0 : 5.0;
            double cityScore = cityMatches ? 20.0 : 0.0;
            double distanceScore = Math.max(0.0, 20.0 - Math.min(distanceKm, 20.0));
            double ratingScore = p.getRatingAvg().doubleValue() * 3.0;
            double workloadScore = Math.max(0.0, 10.0 - (workload * 2.5));
            double total = BigDecimal.valueOf(skillScore + cityScore + distanceScore + ratingScore + workloadScore)
                    .setScale(2, RoundingMode.HALF_UP)
                    .doubleValue();

            candidates.add(new RankedCandidate(p, total,
                    BigDecimal.valueOf(distanceKm).setScale(2, RoundingMode.HALF_UP).doubleValue(),
                    workload));
        }

        candidates.sort(Comparator.comparingDouble(RankedCandidate::score).reversed());
        return candidates;
    }

    public Optional<RankedCandidate> findBestCandidate(BookingEntity booking) {
        return rankCandidates(booking).stream().findFirst();
    }

    public static double haversineKm(double lat1, double lon1, double lat2, double lon2) {
        final double R = 6371.0;
        double dLat = Math.toRadians(lat2 - lat1);
        double dLon = Math.toRadians(lon2 - lon1);
        double a = Math.sin(dLat / 2) * Math.sin(dLat / 2)
                + Math.cos(Math.toRadians(lat1)) * Math.cos(Math.toRadians(lat2))
                * Math.sin(dLon / 2) * Math.sin(dLon / 2);
        double c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
        return R * c;
    }
}
