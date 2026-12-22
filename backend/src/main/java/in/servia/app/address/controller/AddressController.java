package in.servia.app.address.controller;

import in.servia.app.address.entity.AddressEntity;
import in.servia.app.address.service.AddressService;
import in.servia.app.security.SecurityUtils;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/addresses")
public class AddressController {

    private final AddressService addressService;

    public AddressController(AddressService addressService) {
        this.addressService = addressService;
    }

    public record AddressRequest(
            String label,
            @NotBlank String line1,
            String line2,
            String landmark,
            @NotBlank String city,
            String postalCode,
            Double latitude,
            Double longitude,
            String instructions,
            Boolean isDefault
    ) {}

    @GetMapping
    public List<AddressEntity> list() {
        return addressService.listForUser(SecurityUtils.currentUserId());
    }

    @PostMapping
    public AddressEntity create(@Valid @RequestBody AddressRequest req) {
        return addressService.save(SecurityUtils.currentUserId(), null, req.label(), req.line1(),
                req.line2(), req.landmark(), req.city(), req.postalCode(),
                req.latitude(), req.longitude(), req.instructions(), req.isDefault());
    }

    @PutMapping("/{id}")
    public AddressEntity update(@PathVariable String id, @Valid @RequestBody AddressRequest req) {
        return addressService.save(SecurityUtils.currentUserId(), id, req.label(), req.line1(),
                req.line2(), req.landmark(), req.city(), req.postalCode(),
                req.latitude(), req.longitude(), req.instructions(), req.isDefault());
    }

    @PatchMapping("/{id}/default")
    public AddressEntity setDefault(@PathVariable String id) {
        return addressService.setDefault(SecurityUtils.currentUserId(), id);
    }

    @DeleteMapping("/{id}")
    public Map<String, Object> delete(@PathVariable String id) {
        addressService.delete(SecurityUtils.currentUserId(), id);
        return Map.of("deleted", true, "id", id);
    }
}
