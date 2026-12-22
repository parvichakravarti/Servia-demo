package in.servia.app.provider.controller;

import in.servia.app.payout.entity.ProviderPayoutDemoEntity;
import in.servia.app.provider.entity.*;
import in.servia.app.provider.service.ProviderService;
import in.servia.app.storage.service.FileStorageService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api")
public class ProviderController {

    private final ProviderService providerService;
    private final FileStorageService storageService;

    public ProviderController(ProviderService providerService, FileStorageService storageService) {
        this.providerService = providerService;
        this.storageService = storageService;
    }

    public record RejectRequest(@NotBlank(message = "Rejection reason is mandatory") String reason) {}

    @GetMapping("/providers/public")
    public List<Map<String, Object>> publicDirectory(@RequestParam(required = false) String city) {
        return providerService.publicDirectory(city);
    }

    @GetMapping("/provider/dashboard")
    public Map<String, Object> dashboard() {
        return providerService.dashboard();
    }

    @PatchMapping("/provider/availability/online")
    public ProviderEntity setOnline(@RequestBody Map<String, Boolean> body) {
        return providerService.toggleOnline(Boolean.TRUE.equals(body.get("online")));
    }

    @GetMapping("/provider/availability")
    public List<ProviderAvailabilityEntity> availability() {
        return providerService.myAvailability();
    }

    @PostMapping("/provider/availability")
    public ProviderAvailabilityEntity addAvailability(@RequestBody Map<String, Object> body) {
        return providerService.saveAvailability(
                (String) body.get("dayOfWeek"),
                (String) body.get("startTime"),
                (String) body.get("endTime"),
                (String) body.get("breakStart"),
                (String) body.get("breakEnd"),
                Boolean.TRUE.equals(body.get("isLeave")),
                (String) body.get("leaveDate"),
                (String) body.get("leaveReason")
        );
    }

    @PostMapping("/provider/attendance/check-in")
    public ProviderAttendanceEntity checkIn(@RequestBody(required = false) Map<String, String> body) {
        return providerService.checkIn(body == null ? null : body.get("notes"));
    }

    @PostMapping("/provider/attendance/check-out")
    public ProviderAttendanceEntity checkOut() {
        return providerService.checkOut();
    }

    @GetMapping("/provider/attendance")
    public List<ProviderAttendanceEntity> attendance() {
        return providerService.attendanceHistory();
    }

    @GetMapping("/provider/leads")
    public List<Map<String, Object>> leads() {
        return providerService.leads();
    }

    @PostMapping("/provider/leads/{bookingId}/accept")
    public Map<String, Object> accept(@PathVariable String bookingId) {
        return providerService.acceptJob(bookingId);
    }

    @PostMapping("/provider/leads/{bookingId}/reject")
    public Map<String, Object> reject(@PathVariable String bookingId, @Valid @RequestBody RejectRequest req) {
        return providerService.rejectJob(bookingId, req.reason());
    }

    @GetMapping("/provider/kyc")
    public List<ProviderKycEntity> kycDocs() {
        return providerService.myKycDocs();
    }

    @PostMapping("/provider/kyc")
    public ProviderKycEntity submitKyc(
            @RequestParam(defaultValue = "IDENTITY") String docType,
            @RequestParam(required = false) String docNumberMasked,
            @RequestParam(required = false) MultipartFile file,
            @RequestParam(required = false) String fileName) throws IOException {
        FileStorageService.StoredFile stored = (file != null && !file.isEmpty())
                ? storageService.store("kyc", file)
                : storageService.storeDemoPlaceholder("kyc", fileName == null ? "demo_kyc.txt" : fileName, "Demo KYC document placeholder");
        return providerService.submitKyc(docType, docNumberMasked, stored.originalFileName(), stored.storageKey(), stored.mimeType());
    }

    @GetMapping("/provider/earnings")
    public Map<String, Object> earnings() {
        return providerService.earningsSummary(providerService.requireCurrentProvider());
    }

    @PostMapping("/provider/payouts/demo")
    public ProviderPayoutDemoEntity requestPayout() {
        return providerService.requestDemoPayout();
    }

    @GetMapping("/provider/performance")
    public Map<String, Object> performance() {
        return providerService.performance(providerService.requireCurrentProvider());
    }
}
