package in.servia.app.auth.service;

import in.servia.app.audit.service.AuditService;
import in.servia.app.auth.dto.AuthDtos.*;
import in.servia.app.customer.entity.CustomerEntity;
import in.servia.app.customer.repository.CustomerRepository;
import in.servia.app.membership.entity.LoyaltyPointEntity;
import in.servia.app.membership.entity.LoyaltyTransactionEntity;
import in.servia.app.membership.repository.LoyaltyPointRepository;
import in.servia.app.membership.repository.LoyaltyTransactionRepository;
import in.servia.app.provider.entity.ProviderAvailabilityEntity;
import in.servia.app.provider.entity.ProviderEntity;
import in.servia.app.provider.entity.ProviderSkillEntity;
import in.servia.app.provider.repository.ProviderAvailabilityRepository;
import in.servia.app.provider.repository.ProviderRepository;
import in.servia.app.provider.repository.ProviderSkillRepository;
import in.servia.app.referral.entity.ReferralDemoEntity;
import in.servia.app.referral.repository.ReferralDemoRepository;
import in.servia.app.security.JwtService;
import in.servia.app.security.ServiaUserDetails;
import in.servia.app.user.entity.RefreshTokenEntity;
import in.servia.app.user.entity.RoleEntity;
import in.servia.app.user.entity.UserEntity;
import in.servia.app.user.repository.RefreshTokenRepository;
import in.servia.app.user.repository.RoleRepository;
import in.servia.app.user.repository.UserRepository;
import in.servia.app.wallet.entity.WalletDemoEntity;
import in.servia.app.wallet.repository.WalletDemoRepository;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.authentication.BadCredentialsException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.*;

@Service
public class AuthService {

    private final UserRepository userRepo;
    private final RoleRepository roleRepo;
    private final RefreshTokenRepository refreshRepo;
    private final CustomerRepository customerRepo;
    private final ProviderRepository providerRepo;
    private final ProviderSkillRepository skillRepo;
    private final ProviderAvailabilityRepository availabilityRepo;
    private final WalletDemoRepository walletRepo;
    private final LoyaltyPointRepository loyaltyRepo;
    private final LoyaltyTransactionRepository loyaltyTxRepo;
    private final ReferralDemoRepository referralRepo;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final AuditService auditService;

    @Value("${servia.demo.seed-enabled:true}")
    private boolean demoEnabled;

    public AuthService(
            UserRepository userRepo,
            RoleRepository roleRepo,
            RefreshTokenRepository refreshRepo,
            CustomerRepository customerRepo,
            ProviderRepository providerRepo,
            ProviderSkillRepository skillRepo,
            ProviderAvailabilityRepository availabilityRepo,
            WalletDemoRepository walletRepo,
            LoyaltyPointRepository loyaltyRepo,
            LoyaltyTransactionRepository loyaltyTxRepo,
            ReferralDemoRepository referralRepo,
            PasswordEncoder passwordEncoder,
            JwtService jwtService,
            AuditService auditService) {
        this.userRepo = userRepo;
        this.roleRepo = roleRepo;
        this.refreshRepo = refreshRepo;
        this.customerRepo = customerRepo;
        this.providerRepo = providerRepo;
        this.skillRepo = skillRepo;
        this.availabilityRepo = availabilityRepo;
        this.walletRepo = walletRepo;
        this.loyaltyRepo = loyaltyRepo;
        this.loyaltyTxRepo = loyaltyTxRepo;
        this.referralRepo = referralRepo;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
        this.auditService = auditService;
    }

    @Transactional
    public Map<String, Object> registerCustomer(CustomerRegisterRequest req) {
        validateUniqueUser(req.username(), req.phone());
        RoleEntity role = roleRepo.findByName("ROLE_CUSTOMER")
                .orElseThrow(() -> new IllegalStateException("ROLE_CUSTOMER missing"));

        UserEntity user = createUser(req.username(), req.fullName(), req.phone(), req.email(), req.password(), req.city(), role);

        CustomerEntity customer = new CustomerEntity();
        customer.setId(UUID.randomUUID().toString());
        customer.setUserId(user.getId());
        customer.setReferralCode(generateReferralCode(req.username()));
        customer.setReferredByCode(req.referralCode());
        customerRepo.save(customer);

        WalletDemoEntity wallet = new WalletDemoEntity();
        wallet.setId(UUID.randomUUID().toString());
        wallet.setUserId(user.getId());
        wallet.setBalance(new BigDecimal("500.00"));
        walletRepo.save(wallet);

        LoyaltyPointEntity lp = new LoyaltyPointEntity();
        lp.setId(UUID.randomUUID().toString());
        lp.setCustomerId(customer.getId());
        lp.setPointsBalance(100);
        lp.setLifetimeEarned(100);
        loyaltyRepo.save(lp);

        LoyaltyTransactionEntity welcomeTx = new LoyaltyTransactionEntity();
        welcomeTx.setId(UUID.randomUUID().toString());
        welcomeTx.setCustomerId(customer.getId());
        welcomeTx.setPointsDelta(100);
        welcomeTx.setReason("Welcome bonus points");
        loyaltyTxRepo.save(welcomeTx);

        if (req.referralCode() != null && !req.referralCode().isBlank()) {
            customerRepo.findByReferralCode(req.referralCode().trim().toUpperCase()).ifPresent(referrer -> {
                ReferralDemoEntity ref = new ReferralDemoEntity();
                ref.setId(UUID.randomUUID().toString());
                ref.setReferrerCustomerId(referrer.getId());
                ref.setReferredPhone(req.phone());
                ref.setReferralCode(referrer.getReferralCode());
                ref.setRewardPoints(250);
                ref.setStatus("REWARDED_DEMO");
                referralRepo.save(ref);
            });
        }

        auditService.log(user.getId(), "CUSTOMER", "REGISTER_CUSTOMER", "USER", user.getId(), "Customer registered: " + user.getUsername());
        return issueTokenBundle(user);
    }

    @Transactional
    public Map<String, Object> registerProvider(ProviderRegisterRequest req) {
        validateUniqueUser(req.username(), req.phone());
        RoleEntity role = roleRepo.findByName("ROLE_PROVIDER")
                .orElseThrow(() -> new IllegalStateException("ROLE_PROVIDER missing"));

        UserEntity user = createUser(req.username(), req.fullName(), req.phone(), null, req.password(), req.city(), role);

        ProviderEntity provider = new ProviderEntity();
        provider.setId(UUID.randomUUID().toString());
        provider.setUserId(user.getId());
        provider.setBusinessName(req.businessName().trim());
        provider.setBio(req.bio() == null ? "Verified Servia home service partner" : req.bio());
        provider.setExperienceYears(req.experienceYears() == null ? 2 : Math.max(0, req.experienceYears()));
        provider.setServiceCity(req.city() == null || req.city().isBlank() ? "Gurgaon" : req.city());
        provider.setServiceArea(req.serviceArea() == null || req.serviceArea().isBlank() ? "Central Zone" : req.serviceArea());
        provider.setVerificationStatus("PENDING_VERIFICATION");
        provider.setOnlineAvailable(false);
        providerRepo.save(provider);

        List<String> cats = (req.categoryIds() == null || req.categoryIds().isEmpty())
                ? List.of("cat-elec-01")
                : req.categoryIds();
        for (String catId : cats) {
            ProviderSkillEntity skill = new ProviderSkillEntity();
            skill.setId(UUID.randomUUID().toString());
            skill.setProviderId(provider.getId());
            skill.setCategoryId(catId);
            skill.setSkillName("Certified Technician");
            skill.setCertified(true);
            skillRepo.save(skill);
        }

        for (String day : List.of("MON", "TUE", "WED", "THU", "FRI", "SAT")) {
            ProviderAvailabilityEntity av = new ProviderAvailabilityEntity();
            av.setId(UUID.randomUUID().toString());
            av.setProviderId(provider.getId());
            av.setDayOfWeek(day);
            av.setStartTime("09:00");
            av.setEndTime("20:00");
            availabilityRepo.save(av);
        }

        WalletDemoEntity wallet = new WalletDemoEntity();
        wallet.setId(UUID.randomUUID().toString());
        wallet.setUserId(user.getId());
        wallet.setBalance(BigDecimal.ZERO);
        walletRepo.save(wallet);

        auditService.log(user.getId(), "PROVIDER", "REGISTER_PROVIDER", "PROVIDER", provider.getId(), "Partner registered pending KYC");
        return issueTokenBundle(user);
    }

    public Map<String, Object> login(LoginRequest req) {
        UserEntity user = userRepo.findByUsernameIgnoreCase(req.username().trim())
                .or(() -> userRepo.findByPhone(req.username().trim()))
                .orElseThrow(() -> new BadCredentialsException("Invalid username or password"));

        if ("BLOCKED".equalsIgnoreCase(user.getAccountStatus()) || "SUSPENDED".equalsIgnoreCase(user.getAccountStatus())) {
            throw new BadCredentialsException("Account is " + user.getAccountStatus().toLowerCase());
        }
        if (!passwordEncoder.matches(req.password(), user.getPasswordHash())) {
            user.setFailedLoginAttempts(user.getFailedLoginAttempts() + 1);
            userRepo.save(user);
            throw new BadCredentialsException("Invalid username or password");
        }
        user.setFailedLoginAttempts(0);
        userRepo.save(user);

        auditService.log(user.getId(), primaryRole(user), "LOGIN", "USER", user.getId(), "Password login");
        return issueTokenBundle(user);
    }

    public Map<String, Object> demoLogin(DemoLoginRequest req) {
        if (!demoEnabled) {
            throw new IllegalStateException("Demo login is disabled in this environment");
        }
        String role = (req.role() == null ? "CUSTOMER" : req.role().trim().toUpperCase());
        String targetUsername = switch (role) {
            case "CUSTOMER" -> "aarav_customer";
            case "PROVIDER" -> "vikram_partner";
            case "ADMIN" -> "servia_admin";
            default -> throw new IllegalArgumentException("Invalid role: " + role);
        };
        UserEntity user = userRepo.findByUsernameIgnoreCase(targetUsername)
                .orElseThrow(() -> new IllegalStateException("Demo account not seeded: " + targetUsername));
        Map<String, Object> bundle = issueTokenBundle(user);
        bundle.put("demo", true);
        bundle.put("message", "Demo mode login active. Use username/password for full account testing.");
        return bundle;
    }

    @Transactional
    public Map<String, Object> refresh(RefreshRequest req) {
        String hash = jwtService.hashToken(req.refreshToken());
        RefreshTokenEntity stored = refreshRepo.findByTokenHash(hash)
                .orElseThrow(() -> new BadCredentialsException("Invalid refresh token"));
        if (stored.isRevoked() || stored.getExpiresAt().isBefore(Instant.now())) {
            throw new BadCredentialsException("Refresh token expired or revoked");
        }
        stored.setRevoked(true);
        refreshRepo.save(stored);
        UserEntity user = userRepo.findById(stored.getUserId())
                .orElseThrow(() -> new BadCredentialsException("User not found"));
        return issueTokenBundle(user);
    }

    @Transactional
    public void logout(String userId) {
        List<RefreshTokenEntity> tokens = refreshRepo.findByUserIdAndRevokedFalse(userId);
        tokens.forEach(t -> t.setRevoked(true));
        refreshRepo.saveAll(tokens);
        auditService.log(userId, "USER", "LOGOUT", "USER", userId, "User logged out");
    }

    public Map<String, Object> profile(UserEntity user) {
        Map<String, Object> map = new LinkedHashMap<>();
        map.put("id", user.getId());
        map.put("username", user.getUsername());
        map.put("fullName", user.getFullName());
        map.put("phone", user.getPhone());
        map.put("email", user.getEmail());
        map.put("city", user.getCity());
        map.put("preferredLanguage", user.getPreferredLanguage());
        map.put("avatarUrl", user.getAvatarUrl());
        map.put("accountStatus", user.getAccountStatus());
        map.put("role", primaryRole(user));
        map.put("roles", user.getRoles().stream().map(RoleEntity::getName).toList());
        customerRepo.findByUserId(user.getId()).ifPresent(c -> {
            map.put("customerId", c.getId());
            map.put("loyaltyTier", c.getLoyaltyTier());
            map.put("referralCode", c.getReferralCode());
            map.put("emergencyContactPhone", c.getEmergencyContactPhone());
        });
        providerRepo.findByUserId(user.getId()).ifPresent(p -> {
            map.put("providerId", p.getId());
            map.put("businessName", p.getBusinessName());
            map.put("verificationStatus", p.getVerificationStatus());
            map.put("verifiedBadge", p.isVerifiedBadge());
            map.put("onlineAvailable", p.isOnlineAvailable());
            map.put("serviceCity", p.getServiceCity());
            map.put("serviceArea", p.getServiceArea());
        });
        return map;
    }

    @Transactional
    public Map<String, Object> updateProfile(String userId, UpdateProfileRequest req) {
        UserEntity user = userRepo.findById(userId).orElseThrow();
        user.setFullName(req.fullName().trim());
        user.setEmail(req.email());
        if (req.city() != null && !req.city().isBlank()) user.setCity(req.city().trim());
        if (req.preferredLanguage() != null && Set.of("en", "hi", "mr").contains(req.preferredLanguage())) {
            user.setPreferredLanguage(req.preferredLanguage());
        }
        if (req.avatarUrl() != null) user.setAvatarUrl(req.avatarUrl());
        user.setUpdatedAt(Instant.now());
        userRepo.save(user);

        if (req.emergencyContactPhone() != null) {
            customerRepo.findByUserId(userId).ifPresent(c -> {
                c.setEmergencyContactPhone(req.emergencyContactPhone());
                c.setUpdatedAt(Instant.now());
                customerRepo.save(c);
            });
        }
        return profile(user);
    }

    @Transactional
    public void changePassword(String userId, ChangePasswordRequest req) {
        UserEntity user = userRepo.findById(userId).orElseThrow();
        if (!passwordEncoder.matches(req.currentPassword(), user.getPasswordHash())) {
            throw new BadCredentialsException("Current password is incorrect");
        }
        user.setPasswordHash(passwordEncoder.encode(req.newPassword()));
        user.setUpdatedAt(Instant.now());
        userRepo.save(user);
        auditService.log(userId, primaryRole(user), "CHANGE_PASSWORD", "USER", userId, "Password updated");
    }

    private void validateUniqueUser(String username, String phone) {
        if (userRepo.existsByUsernameIgnoreCase(username.trim())) {
            throw new IllegalArgumentException("Username is already taken");
        }
        if (userRepo.existsByPhone(phone.trim())) {
            throw new IllegalArgumentException("Phone number is already registered");
        }
    }

    private UserEntity createUser(String username, String fullName, String phone, String email, String rawPassword, String city, RoleEntity role) {
        UserEntity user = new UserEntity();
        user.setId(UUID.randomUUID().toString());
        user.setUsername(username.trim().toLowerCase());
        user.setFullName(fullName.trim());
        user.setPhone(phone.trim());
        user.setEmail(email);
        user.setPasswordHash(passwordEncoder.encode(rawPassword));
        user.setCity(city == null || city.isBlank() ? "Gurgaon" : city.trim());
        user.setAccountStatus("ACTIVE");
        user.getRoles().add(role);
        return userRepo.save(user);
    }

    private Map<String, Object> issueTokenBundle(UserEntity user) {
        ServiaUserDetails details = new ServiaUserDetails(user);
        String accessToken = jwtService.generateAccessToken(details);
        String rawRefresh = UUID.randomUUID() + "." + UUID.randomUUID();
        RefreshTokenEntity rt = new RefreshTokenEntity();
        rt.setId(UUID.randomUUID().toString());
        rt.setUserId(user.getId());
        rt.setTokenHash(jwtService.hashToken(rawRefresh));
        rt.setExpiresAt(Instant.now().plusMillis(jwtService.getRefreshExpirationMs()));
        refreshRepo.save(rt);

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("token", accessToken);
        res.put("accessToken", accessToken);
        res.put("refreshToken", rawRefresh);
        res.put("role", details.getPrimaryRole());
        res.put("user", profile(user));
        return res;
    }

    private String primaryRole(UserEntity user) {
        return user.getRoles().stream()
                .map(r -> r.getName().replace("ROLE_", ""))
                .findFirst()
                .orElse("CUSTOMER");
    }

    private String generateReferralCode(String username) {
        String clean = username.replaceAll("[^A-Za-z0-9]", "").toUpperCase();
        String prefix = clean.length() >= 4 ? clean.substring(0, 4) : (clean + "SERV").substring(0, 4);
        return prefix + (1000 + new Random().nextInt(9000));
    }
}
