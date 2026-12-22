package in.servia.app.catalog.service.service;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import in.servia.app.catalog.category.entity.ServiceCategoryEntity;
import in.servia.app.catalog.category.repository.ServiceCategoryRepository;
import in.servia.app.catalog.service.entity.PricingRuleEntity;
import in.servia.app.catalog.service.entity.ServiceAreaEntity;
import in.servia.app.catalog.service.entity.ServiceItemEntity;
import in.servia.app.catalog.service.repository.PricingRuleRepository;
import in.servia.app.catalog.service.repository.ServiceAreaRepository;
import in.servia.app.catalog.service.repository.ServiceItemRepository;
import in.servia.app.provider.entity.ProviderEntity;
import in.servia.app.provider.entity.ProviderSkillEntity;
import in.servia.app.provider.repository.ProviderRepository;
import in.servia.app.provider.repository.ProviderSkillRepository;
import in.servia.app.review.entity.ReviewEntity;
import in.servia.app.review.repository.ReviewRepository;
import in.servia.app.user.entity.UserEntity;
import in.servia.app.user.repository.UserRepository;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.*;

@Service
public class CatalogService {

    private final ServiceCategoryRepository categoryRepo;
    private final ServiceItemRepository serviceRepo;
    private final ServiceAreaRepository areaRepo;
    private final PricingRuleRepository pricingRuleRepo;
    private final ReviewRepository reviewRepo;
    private final ProviderRepository providerRepo;
    private final ProviderSkillRepository skillRepo;
    private final UserRepository userRepo;
    private final ObjectMapper objectMapper;

    public CatalogService(
            ServiceCategoryRepository categoryRepo,
            ServiceItemRepository serviceRepo,
            ServiceAreaRepository areaRepo,
            PricingRuleRepository pricingRuleRepo,
            ReviewRepository reviewRepo,
            ProviderRepository providerRepo,
            ProviderSkillRepository skillRepo,
            UserRepository userRepo,
            ObjectMapper objectMapper) {
        this.categoryRepo = categoryRepo;
        this.serviceRepo = serviceRepo;
        this.areaRepo = areaRepo;
        this.pricingRuleRepo = pricingRuleRepo;
        this.reviewRepo = reviewRepo;
        this.providerRepo = providerRepo;
        this.skillRepo = skillRepo;
        this.userRepo = userRepo;
        this.objectMapper = objectMapper;
    }

    public List<ServiceCategoryEntity> listCategories(boolean includeInactive) {
        return includeInactive
                ? categoryRepo.findAllByOrderByDisplayOrderAsc()
                : categoryRepo.findByActiveTrueOrderByDisplayOrderAsc();
    }

    public List<Map<String, Object>> searchServices(String categoryId, String query, String city, Boolean popular, Boolean recommended, boolean includeInactive) {
        Map<String, ServiceCategoryEntity> catMap = new HashMap<>();
        categoryRepo.findAll().forEach(c -> catMap.put(c.getId(), c));

        List<ServiceItemEntity> all = includeInactive
                ? serviceRepo.findAll()
                : serviceRepo.findByActiveTrueOrderByPopularDescRatingAvgDesc();

        String q = query == null ? "" : query.trim().toLowerCase();
        return all.stream()
                .filter(s -> categoryId == null || categoryId.isBlank() || s.getCategoryId().equals(categoryId))
                .filter(s -> popular == null || !popular || s.isPopular())
                .filter(s -> recommended == null || !recommended || s.isRecommended())
                .filter(s -> {
                    if (q.isBlank()) return true;
                    ServiceCategoryEntity cat = catMap.get(s.getCategoryId());
                    String catName = cat == null ? "" : cat.getName().toLowerCase();
                    return s.getName().toLowerCase().contains(q)
                            || (s.getShortDescription() != null && s.getShortDescription().toLowerCase().contains(q))
                            || s.getDescription().toLowerCase().contains(q)
                            || catName.contains(q);
                })
                .map(s -> toDto(s, catMap.get(s.getCategoryId()), city))
                .toList();
    }

    public Map<String, Object> serviceDetails(String id, String city) {
        ServiceItemEntity s = serviceRepo.findById(id)
                .or(() -> serviceRepo.findBySlug(id))
                .orElseThrow(() -> new NoSuchElementException("Service not found: " + id));
        ServiceCategoryEntity cat = categoryRepo.findById(s.getCategoryId()).orElse(null);

        Map<String, Object> dto = new LinkedHashMap<>(toDto(s, cat, city));

        List<ReviewEntity> reviews = reviewRepo.findByServiceIdAndModerationStatusOrderByCreatedAtDesc(s.getId(), "PUBLISHED");
        dto.put("reviews", reviews);

        Set<String> skilledProviderIds = new HashSet<>();
        skillRepo.findByCategoryId(s.getCategoryId()).forEach(sk -> skilledProviderIds.add(sk.getProviderId()));
        List<Map<String, Object>> availableProviders = providerRepo.findByVerificationStatus("APPROVED").stream()
                .filter(p -> skilledProviderIds.isEmpty() || skilledProviderIds.contains(p.getId()))
                .filter(p -> city == null || city.isBlank() || p.getServiceCity().equalsIgnoreCase(city))
                .map(p -> {
                    UserEntity u = userRepo.findById(p.getUserId()).orElse(null);
                    Map<String, Object> pm = new LinkedHashMap<>();
                    pm.put("id", p.getId());
                    pm.put("businessName", p.getBusinessName());
                    pm.put("fullName", u != null ? u.getFullName() : p.getBusinessName());
                    pm.put("city", p.getServiceCity());
                    pm.put("area", p.getServiceArea());
                    pm.put("experienceYears", p.getExperienceYears());
                    pm.put("ratingAvg", p.getRatingAvg());
                    pm.put("totalReviews", p.getTotalReviews());
                    pm.put("completedJobs", p.getCompletedJobs());
                    pm.put("verifiedBadge", p.isVerifiedBadge());
                    pm.put("backgroundVerified", p.isBackgroundVerified());
                    pm.put("onlineAvailable", p.isOnlineAvailable());
                    return pm;
                })
                .toList();
        dto.put("availableProviders", availableProviders);

        dto.put("availableSlots", List.of(
                "09:00 AM - 10:00 AM",
                "11:00 AM - 12:00 PM",
                "02:00 PM - 03:00 PM",
                "04:00 PM - 05:00 PM",
                "06:00 PM - 07:00 PM"
        ));
        return dto;
    }

    public List<ServiceAreaEntity> listAreas(String city) {
        if (city != null && !city.isBlank()) {
            return areaRepo.findByCityIgnoreCaseAndActiveTrue(city.trim());
        }
        return areaRepo.findByActiveTrue();
    }

    public List<String> listCities() {
        return areaRepo.findByActiveTrue().stream()
                .map(ServiceAreaEntity::getCity)
                .distinct()
                .sorted()
                .toList();
    }

    public List<PricingRuleEntity> activePricingRules() {
        return pricingRuleRepo.findByActiveTrue();
    }

    public BigDecimal computeEffectivePrice(ServiceItemEntity service, String city, boolean emergency) {
        BigDecimal price = service.getBasePrice().multiply(service.getDynamicPricingFactor());
        for (PricingRuleEntity rule : pricingRuleRepo.findByActiveTrue()) {
            boolean cityMatch = rule.getCity() == null || rule.getCity().isBlank() || (city != null && rule.getCity().equalsIgnoreCase(city));
            boolean catMatch = rule.getCategoryId() == null || rule.getCategoryId().isBlank() || rule.getCategoryId().equals(service.getCategoryId());
            if (!cityMatch || !catMatch) continue;
            if ("EMERGENCY".equalsIgnoreCase(rule.getRuleType()) && !emergency) continue;
            price = price.multiply(rule.getMultiplier()).add(rule.getFlatSurcharge());
        }
        return price.setScale(2, RoundingMode.HALF_UP);
    }

    private Map<String, Object> toDto(ServiceItemEntity s, ServiceCategoryEntity cat, String city) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", s.getId());
        m.put("slug", s.getSlug());
        m.put("categoryId", s.getCategoryId());
        m.put("category", cat != null ? cat.getName() : "Home Services");
        m.put("iconKey", cat != null ? cat.getIconKey() : "home_repair_service");
        m.put("colorHex", cat != null ? cat.getColorHex() : "#FFEAD9");
        m.put("name", s.getName());
        m.put("shortDescription", s.getShortDescription());
        m.put("description", s.getDescription());
        m.put("inclusions", parseStringList(s.getInclusionsJson()));
        m.put("exclusions", parseStringList(s.getExclusionsJson()));
        m.put("price", computeEffectivePrice(s, city, false));
        m.put("basePrice", s.getBasePrice());
        m.put("durationMinutes", s.getDurationMinutes());
        m.put("warrantyDays", s.getWarrantyDays());
        m.put("warrantyTerms", s.getWarrantyTerms());
        m.put("imageUrl", s.getImageUrl());
        m.put("rating", s.getRatingAvg());
        m.put("reviewCount", s.getReviewCount());
        m.put("popular", s.isPopular());
        m.put("recommended", s.isRecommended());
        m.put("emergencySupported", s.isEmergencySupported());
        m.put("active", s.isActive());
        return m;
    }

    private List<String> parseStringList(String json) {
        try {
            return objectMapper.readValue(json == null ? "[]" : json, new TypeReference<>() {});
        } catch (Exception ex) {
            return List.of();
        }
    }
}
