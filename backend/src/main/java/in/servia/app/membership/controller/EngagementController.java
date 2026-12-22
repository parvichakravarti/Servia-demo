package in.servia.app.membership.controller;

import com.fasterxml.jackson.databind.ObjectMapper;
import in.servia.app.customer.entity.CorporateAccountEntity;
import in.servia.app.customer.entity.CustomerEntity;
import in.servia.app.customer.entity.FamilyAccountEntity;
import in.servia.app.customer.entity.FavouriteEntity;
import in.servia.app.customer.repository.CorporateAccountRepository;
import in.servia.app.customer.repository.CustomerRepository;
import in.servia.app.customer.repository.FamilyAccountRepository;
import in.servia.app.customer.repository.FavouriteRepository;
import in.servia.app.membership.entity.*;
import in.servia.app.membership.repository.*;
import in.servia.app.referral.entity.ReferralDemoEntity;
import in.servia.app.referral.repository.ReferralDemoRepository;
import in.servia.app.security.SecurityUtils;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.*;

@RestController
@RequestMapping("/api")
public class EngagementController {

    private final FavouriteRepository favRepo;
    private final CustomerRepository customerRepo;
    private final LoyaltyPointRepository loyaltyRepo;
    private final LoyaltyTransactionRepository loyaltyTxRepo;
    private final ReferralDemoRepository referralRepo;
    private final MembershipDemoRepository membershipRepo;
    private final AmcPlanRepository amcPlanRepo;
    private final AmcSubscriptionRepository amcSubRepo;
    private final CorporateAccountRepository corpRepo;
    private final FamilyAccountRepository familyRepo;
    private final ObjectMapper objectMapper;

    public EngagementController(
            FavouriteRepository favRepo,
            CustomerRepository customerRepo,
            LoyaltyPointRepository loyaltyRepo,
            LoyaltyTransactionRepository loyaltyTxRepo,
            ReferralDemoRepository referralRepo,
            MembershipDemoRepository membershipRepo,
            AmcPlanRepository amcPlanRepo,
            AmcSubscriptionRepository amcSubRepo,
            CorporateAccountRepository corpRepo,
            FamilyAccountRepository familyRepo,
            ObjectMapper objectMapper) {
        this.favRepo = favRepo;
        this.customerRepo = customerRepo;
        this.loyaltyRepo = loyaltyRepo;
        this.loyaltyTxRepo = loyaltyTxRepo;
        this.referralRepo = referralRepo;
        this.membershipRepo = membershipRepo;
        this.amcPlanRepo = amcPlanRepo;
        this.amcSubRepo = amcSubRepo;
        this.corpRepo = corpRepo;
        this.familyRepo = familyRepo;
        this.objectMapper = objectMapper;
    }

    @GetMapping("/favourites")
    public List<FavouriteEntity> favourites() {
        CustomerEntity c = requireCustomer();
        return favRepo.findByCustomerId(c.getId());
    }

    @PostMapping("/favourites/toggle")
    public Map<String, Object> toggleFavourite(@RequestBody Map<String, String> body) {
        CustomerEntity c = requireCustomer();
        String serviceId = body.get("serviceId");
        String providerId = body.get("providerId");
        if (serviceId != null && !serviceId.isBlank()) {
            Optional<FavouriteEntity> ex = favRepo.findByCustomerIdAndServiceId(c.getId(), serviceId);
            if (ex.isPresent()) {
                favRepo.delete(ex.get());
                return Map.of("favourited", false, "serviceId", serviceId);
            }
            FavouriteEntity f = new FavouriteEntity();
            f.setId(UUID.randomUUID().toString());
            f.setCustomerId(c.getId());
            f.setServiceId(serviceId);
            f.setFavType("SERVICE");
            favRepo.save(f);
            return Map.of("favourited", true, "serviceId", serviceId);
        }
        if (providerId != null && !providerId.isBlank()) {
            Optional<FavouriteEntity> ex = favRepo.findByCustomerIdAndProviderId(c.getId(), providerId);
            if (ex.isPresent()) {
                favRepo.delete(ex.get());
                return Map.of("favourited", false, "providerId", providerId);
            }
            FavouriteEntity f = new FavouriteEntity();
            f.setId(UUID.randomUUID().toString());
            f.setCustomerId(c.getId());
            f.setProviderId(providerId);
            f.setFavType("PROVIDER");
            favRepo.save(f);
            return Map.of("favourited", true, "providerId", providerId);
        }
        throw new IllegalArgumentException("serviceId or providerId is required");
    }

    @GetMapping("/loyalty")
    public Map<String, Object> loyalty() {
        CustomerEntity c = requireCustomer();
        LoyaltyPointEntity lp = loyaltyRepo.findByCustomerId(c.getId()).orElseGet(() -> {
            LoyaltyPointEntity n = new LoyaltyPointEntity();
            n.setId(UUID.randomUUID().toString());
            n.setCustomerId(c.getId());
            n.setPointsBalance(100);
            n.setLifetimeEarned(100);
            return loyaltyRepo.save(n);
        });
        return Map.of(
                "tier", c.getLoyaltyTier(),
                "points", lp,
                "transactions", loyaltyTxRepo.findByCustomerIdOrderByCreatedAtDesc(c.getId())
        );
    }

    @GetMapping("/referrals")
    public Map<String, Object> referrals() {
        CustomerEntity c = requireCustomer();
        return Map.of(
                "referralCode", c.getReferralCode(),
                "referrals", referralRepo.findByReferrerCustomerIdOrderByCreatedAtDesc(c.getId()),
                "mode", "DEMO_SIMULATION"
        );
    }

    @PostMapping("/referrals/invite")
    public ReferralDemoEntity invite(@RequestBody Map<String, String> body) {
        CustomerEntity c = requireCustomer();
        ReferralDemoEntity r = new ReferralDemoEntity();
        r.setId(UUID.randomUUID().toString());
        r.setReferrerCustomerId(c.getId());
        r.setReferredPhone(body.getOrDefault("phone", "9800000000"));
        r.setReferralCode(c.getReferralCode());
        r.setRewardPoints(250);
        r.setStatus("INVITED");
        return referralRepo.save(r);
    }

    @GetMapping("/memberships")
    public List<MembershipDemoEntity> memberships() {
        return membershipRepo.findByUserIdOrderByStartedAtDesc(SecurityUtils.currentUserId());
    }

    @PostMapping("/memberships/subscribe")
    public MembershipDemoEntity subscribeMembership(@RequestBody(required = false) Map<String, String> body) {
        String planCode = body == null ? "PLUS_ANNUAL" : body.getOrDefault("planCode", "PLUS_ANNUAL");
        MembershipDemoEntity m = new MembershipDemoEntity();
        m.setId(UUID.randomUUID().toString());
        m.setUserId(SecurityUtils.currentUserId());
        m.setPlanCode(planCode);
        m.setPlanName("Servia Plus Membership (DEMO)");
        m.setDiscountPercent(15);
        m.setPriceDemo(new BigDecimal("499.00"));
        m.setStatus("ACTIVE");
        m.setExpiresAt(Instant.now().plus(365, ChronoUnit.DAYS));
        return membershipRepo.save(m);
    }

    @GetMapping("/amc/plans")
    public List<AmcPlanEntity> amcPlans() {
        return amcPlanRepo.findByActiveTrue();
    }

    @GetMapping("/amc/subscriptions")
    public List<AmcSubscriptionEntity> amcSubscriptions() {
        CustomerEntity c = requireCustomer();
        return amcSubRepo.findByCustomerIdOrderByStartedAtDesc(c.getId());
    }

    @PostMapping("/amc/subscribe")
    public AmcSubscriptionEntity subscribeAmc(@RequestBody Map<String, String> body) {
        CustomerEntity c = requireCustomer();
        AmcPlanEntity plan = amcPlanRepo.findById(body.get("planId"))
                .orElseThrow(() -> new NoSuchElementException("AMC plan not found"));
        AmcSubscriptionEntity sub = new AmcSubscriptionEntity();
        sub.setId(UUID.randomUUID().toString());
        sub.setPlanId(plan.getId());
        sub.setCustomerId(c.getId());
        sub.setStatus("ACTIVE");
        sub.setVisitsRemaining(plan.getVisitsIncluded());
        sub.setExpiresAt(Instant.now().plus(plan.getDurationMonths() * 30L, ChronoUnit.DAYS));
        return amcSubRepo.save(sub);
    }

    @GetMapping("/accounts/corporate")
    public List<CorporateAccountEntity> corporateAccounts() {
        return corpRepo.findByOwnerUserId(SecurityUtils.currentUserId());
    }

    @PostMapping("/accounts/corporate")
    public CorporateAccountEntity createCorporate(@RequestBody Map<String, String> body) {
        CorporateAccountEntity c = new CorporateAccountEntity();
        c.setId(UUID.randomUUID().toString());
        c.setOwnerUserId(SecurityUtils.currentUserId());
        c.setCompanyName(body.getOrDefault("companyName", "Demo Society / Office"));
        c.setGstNumberDemo(body.getOrDefault("gstNumberDemo", "07SERVIA0000A1Z5"));
        c.setCity(body.getOrDefault("city", "Gurgaon"));
        return corpRepo.save(c);
    }

    @GetMapping("/accounts/family")
    public List<FamilyAccountEntity> familyAccounts() {
        return familyRepo.findByOwnerUserId(SecurityUtils.currentUserId());
    }

    @PostMapping("/accounts/family")
    public FamilyAccountEntity createFamily(@RequestBody Map<String, Object> body) throws Exception {
        FamilyAccountEntity f = new FamilyAccountEntity();
        f.setId(UUID.randomUUID().toString());
        f.setOwnerUserId(SecurityUtils.currentUserId());
        f.setFamilyName(String.valueOf(body.getOrDefault("familyName", "My Family")));
        f.setMemberPhonesJson(objectMapper.writeValueAsString(body.getOrDefault("memberPhones", List.of())));
        return familyRepo.save(f);
    }

    private CustomerEntity requireCustomer() {
        return customerRepo.findByUserId(SecurityUtils.currentUserId())
                .orElseThrow(() -> new NoSuchElementException("Customer profile not found"));
    }
}
