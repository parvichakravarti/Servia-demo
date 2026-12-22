package in.servia.app.address.service;

import in.servia.app.address.entity.AddressEntity;
import in.servia.app.address.repository.AddressRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;
import java.util.NoSuchElementException;
import java.util.UUID;

@Service
public class AddressService {

    private final AddressRepository addressRepo;

    public AddressService(AddressRepository addressRepo) {
        this.addressRepo = addressRepo;
    }

    public List<AddressEntity> listForUser(String userId) {
        return addressRepo.findByUserIdOrderByIsDefaultDescCreatedAtDesc(userId);
    }

    @Transactional
    public AddressEntity save(String userId, String id, String label, String line1, String line2,
                              String landmark, String city, String postalCode,
                              Double latitude, Double longitude, String instructions, Boolean isDefault) {
        AddressEntity entity;
        if (id != null && !id.isBlank()) {
            entity = addressRepo.findById(id)
                    .orElseThrow(() -> new NoSuchElementException("Address not found"));
            if (!entity.getUserId().equals(userId)) {
                throw new IllegalArgumentException("Cannot edit another user's address");
            }
        } else {
            entity = new AddressEntity();
            entity.setId(UUID.randomUUID().toString());
            entity.setUserId(userId);
            entity.setCreatedAt(Instant.now());
        }

        if (Boolean.TRUE.equals(isDefault)) {
            List<AddressEntity> existing = addressRepo.findByUserIdOrderByIsDefaultDescCreatedAtDesc(userId);
            existing.forEach(a -> a.setDefault(false));
            addressRepo.saveAll(existing);
        }

        entity.setLabel(label == null || label.isBlank() ? "HOME" : label.trim().toUpperCase());
        entity.setLine1(line1.trim());
        entity.setLine2(line2);
        entity.setLandmark(landmark);
        entity.setCity(city == null || city.isBlank() ? "Gurgaon" : city.trim());
        entity.setPostalCode(postalCode);
        entity.setLatitude(latitude != null ? latitude : 28.4946);
        entity.setLongitude(longitude != null ? longitude : 77.0895);
        entity.setInstructions(instructions);
        entity.setDefault(Boolean.TRUE.equals(isDefault) || addressRepo.findByUserIdOrderByIsDefaultDescCreatedAtDesc(userId).isEmpty());
        entity.setUpdatedAt(Instant.now());
        return addressRepo.save(entity);
    }

    @Transactional
    public void delete(String userId, String id) {
        AddressEntity entity = addressRepo.findById(id)
                .orElseThrow(() -> new NoSuchElementException("Address not found"));
        if (!entity.getUserId().equals(userId)) {
            throw new IllegalArgumentException("Cannot delete another user's address");
        }
        addressRepo.delete(entity);
    }

    @Transactional
    public AddressEntity setDefault(String userId, String id) {
        List<AddressEntity> all = addressRepo.findByUserIdOrderByIsDefaultDescCreatedAtDesc(userId);
        AddressEntity target = null;
        for (AddressEntity a : all) {
            boolean match = a.getId().equals(id);
            a.setDefault(match);
            if (match) target = a;
        }
        if (target == null) throw new NoSuchElementException("Address not found");
        addressRepo.saveAll(all);
        return target;
    }
}
