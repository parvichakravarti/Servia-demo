package in.servia.app.chat.controller;

import in.servia.app.booking.entity.BookingEntity;
import in.servia.app.booking.repository.BookingRepository;
import in.servia.app.booking.service.BookingService;
import in.servia.app.chat.entity.ChatConversationEntity;
import in.servia.app.chat.entity.ChatMessageEntity;
import in.servia.app.chat.repository.ChatConversationRepository;
import in.servia.app.chat.repository.ChatMessageRepository;
import in.servia.app.customer.repository.CustomerRepository;
import in.servia.app.notification.service.NotificationService;
import in.servia.app.provider.repository.ProviderRepository;
import in.servia.app.security.SecurityUtils;
import in.servia.app.user.repository.UserRepository;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import org.springframework.web.bind.annotation.*;

import java.util.*;

@RestController
@RequestMapping("/api/chat")
public class ChatController {

    private final ChatConversationRepository convRepo;
    private final ChatMessageRepository msgRepo;
    private final BookingRepository bookingRepo;
    private final CustomerRepository customerRepo;
    private final ProviderRepository providerRepo;
    private final UserRepository userRepo;
    private final BookingService bookingService;
    private final NotificationService notificationService;

    public ChatController(
            ChatConversationRepository convRepo,
            ChatMessageRepository msgRepo,
            BookingRepository bookingRepo,
            CustomerRepository customerRepo,
            ProviderRepository providerRepo,
            UserRepository userRepo,
            BookingService bookingService,
            NotificationService notificationService) {
        this.convRepo = convRepo;
        this.msgRepo = msgRepo;
        this.bookingRepo = bookingRepo;
        this.customerRepo = customerRepo;
        this.providerRepo = providerRepo;
        this.userRepo = userRepo;
        this.bookingService = bookingService;
        this.notificationService = notificationService;
    }

    public record SendMessageRequest(@NotBlank String message) {}

    @GetMapping("/booking/{bookingId}")
    public Map<String, Object> getConversation(@PathVariable String bookingId) {
        BookingEntity booking = bookingRepo.findById(bookingId)
                .orElseThrow(() -> new NoSuchElementException("Booking not found"));
        bookingService.authorizeBookingAccess(booking);
        ChatConversationEntity conv = getOrCreateConversation(booking);
        List<ChatMessageEntity> msgs = msgRepo.findByConversationIdOrderByCreatedAtAsc(conv.getId());

        String currentUserId = SecurityUtils.currentUserId();
        boolean updated = false;
        for (ChatMessageEntity m : msgs) {
            if (!m.getSenderUserId().equals(currentUserId) && !m.isRead()) {
                m.setRead(true);
                updated = true;
            }
        }
        if (updated) msgRepo.saveAll(msgs);

        return Map.of(
                "conversation", conv,
                "messages", msgs,
                "maskedCallNote", "Demo masked call interface (+91-80-XXXX-1234). Configure PSTN bridge for live calls."
        );
    }

    @PostMapping("/booking/{bookingId}/messages")
    public ChatMessageEntity sendMessage(@PathVariable String bookingId, @Valid @RequestBody SendMessageRequest req) {
        BookingEntity booking = bookingRepo.findById(bookingId)
                .orElseThrow(() -> new NoSuchElementException("Booking not found"));
        bookingService.authorizeBookingAccess(booking);
        ChatConversationEntity conv = getOrCreateConversation(booking);

        String senderId = SecurityUtils.currentUserId();
        String role = SecurityUtils.currentRole();

        ChatMessageEntity msg = new ChatMessageEntity();
        msg.setId(UUID.randomUUID().toString());
        msg.setConversationId(conv.getId());
        msg.setSenderUserId(senderId);
        msg.setSenderRole(role);
        msg.setMessageText(req.message().trim());
        msg = msgRepo.save(msg);

        String recipientId = senderId.equals(conv.getCustomerUserId()) ? conv.getProviderUserId() : conv.getCustomerUserId();
        if (!recipientId.equals(senderId)) {
            notificationService.notifyUser(recipientId, "New message on " + booking.getBookingNumber(), req.message().trim(), "CHAT", booking.getId());
        }
        return msg;
    }

    private ChatConversationEntity getOrCreateConversation(BookingEntity booking) {
        return convRepo.findByBookingId(booking.getId()).orElseGet(() -> {
            String custUserId = customerRepo.findById(booking.getCustomerId())
                    .map(c -> c.getUserId())
                    .orElse(SecurityUtils.currentUserId());
            String provUserId = booking.getProviderId() == null ? custUserId :
                    providerRepo.findById(booking.getProviderId())
                            .map(p -> p.getUserId())
                            .orElse(custUserId);

            String custPhone = userRepo.findById(custUserId).map(u -> maskPhone(u.getPhone())).orElse("+91-XXXXXX0000");
            String provPhone = userRepo.findById(provUserId).map(u -> maskPhone(u.getPhone())).orElse("+91-XXXXXX9999");

            ChatConversationEntity c = new ChatConversationEntity();
            c.setId(UUID.randomUUID().toString());
            c.setBookingId(booking.getId());
            c.setCustomerUserId(custUserId);
            c.setProviderUserId(provUserId);
            c.setMaskedCustomerPhone(custPhone);
            c.setMaskedProviderPhone(provPhone);
            return convRepo.save(c);
        });
    }

    private String maskPhone(String phone) {
        if (phone == null || phone.length() < 4) return "+91-XXXXXX0000";
        return "+91-XXXXXX" + phone.substring(phone.length() - 4);
    }
}
