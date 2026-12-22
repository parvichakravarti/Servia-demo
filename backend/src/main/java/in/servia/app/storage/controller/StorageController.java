package in.servia.app.storage.controller;

import in.servia.app.provider.entity.ProviderEntity;
import in.servia.app.provider.repository.ProviderKycRepository;
import in.servia.app.provider.repository.ProviderRepository;
import in.servia.app.security.SecurityUtils;
import in.servia.app.storage.service.FileStorageService;
import org.springframework.core.io.Resource;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.util.Map;

@RestController
@RequestMapping("/api/files")
public class StorageController {

    private final FileStorageService storageService;
    private final ProviderRepository providerRepo;
    private final ProviderKycRepository kycRepo;

    public StorageController(FileStorageService storageService, ProviderRepository providerRepo, ProviderKycRepository kycRepo) {
        this.storageService = storageService;
        this.providerRepo = providerRepo;
        this.kycRepo = kycRepo;
    }

    @PostMapping("/upload/{folder}")
    public Map<String, Object> upload(@PathVariable String folder, @RequestParam("file") MultipartFile file) throws IOException {
        FileStorageService.StoredFile stored = storageService.store(folder, file);
        return Map.of(
                "storageKey", stored.storageKey(),
                "fileName", stored.originalFileName(),
                "mimeType", stored.mimeType(),
                "uploadedBy", SecurityUtils.currentUserId()
        );
    }

    @GetMapping("/download")
    public ResponseEntity<Resource> download(@RequestParam("key") String storageKey) throws IOException {
        if (storageKey.startsWith("kyc/") && !SecurityUtils.hasRole("ADMIN")) {
            String userId = SecurityUtils.currentUserId();
            ProviderEntity provider = providerRepo.findByUserId(userId)
                    .orElseThrow(() -> new AccessDeniedException("KYC documents are restricted"));
            boolean ownsDoc = kycRepo.findByProviderIdOrderByCreatedAtDesc(provider.getId()).stream()
                    .anyMatch(doc -> doc.getStorageKey().equals(storageKey));
            if (!ownsDoc) {
                throw new AccessDeniedException("Unauthorized KYC document access");
            }
        }
        Resource resource = storageService.load(storageKey);
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, "inline; filename=\"" + resource.getFilename() + "\"")
                .contentType(MediaType.APPLICATION_OCTET_STREAM)
                .body(resource);
    }
}
