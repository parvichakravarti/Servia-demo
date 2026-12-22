package in.servia.app.booking.state;

import org.springframework.stereotype.Component;

import java.util.EnumMap;
import java.util.EnumSet;
import java.util.Map;
import java.util.Set;

@Component
public class BookingStateMachine {

    private static final Map<BookingStatus, Set<BookingStatus>> ALLOWED = new EnumMap<>(BookingStatus.class);

    static {
        ALLOWED.put(BookingStatus.DRAFT, EnumSet.of(
                BookingStatus.PENDING, BookingStatus.AWAITING_PROVIDER, BookingStatus.CANCELLED));
        ALLOWED.put(BookingStatus.PENDING, EnumSet.of(
                BookingStatus.AWAITING_PROVIDER, BookingStatus.PROVIDER_ASSIGNED,
                BookingStatus.ACCEPTED, BookingStatus.CONFIRMED, BookingStatus.CANCELLED));
        ALLOWED.put(BookingStatus.AWAITING_PROVIDER, EnumSet.of(
                BookingStatus.ACCEPTED, BookingStatus.PROVIDER_ASSIGNED,
                BookingStatus.CONFIRMED, BookingStatus.CANCELLED));
        ALLOWED.put(BookingStatus.PROVIDER_ASSIGNED, EnumSet.of(
                BookingStatus.ACCEPTED, BookingStatus.CONFIRMED,
                BookingStatus.AWAITING_PROVIDER, BookingStatus.ON_THE_WAY, BookingStatus.CANCELLED));
        ALLOWED.put(BookingStatus.ACCEPTED, EnumSet.of(
                BookingStatus.CONFIRMED, BookingStatus.ON_THE_WAY,
                BookingStatus.IN_PROGRESS, BookingStatus.CANCELLED));
        ALLOWED.put(BookingStatus.CONFIRMED, EnumSet.of(
                BookingStatus.ON_THE_WAY, BookingStatus.IN_PROGRESS, BookingStatus.CANCELLED));
        ALLOWED.put(BookingStatus.ON_THE_WAY, EnumSet.of(
                BookingStatus.IN_PROGRESS, BookingStatus.CANCELLED, BookingStatus.DISPUTED));
        ALLOWED.put(BookingStatus.IN_PROGRESS, EnumSet.of(
                BookingStatus.COMPLETED, BookingStatus.DISPUTED));
        ALLOWED.put(BookingStatus.COMPLETED, EnumSet.of(
                BookingStatus.DISPUTED, BookingStatus.REFUND_PENDING));
        ALLOWED.put(BookingStatus.CANCELLED, EnumSet.of(
                BookingStatus.REFUND_PENDING));
        ALLOWED.put(BookingStatus.REFUND_PENDING, EnumSet.of(
                BookingStatus.REFUNDED, BookingStatus.DISPUTED));
        ALLOWED.put(BookingStatus.DISPUTED, EnumSet.of(
                BookingStatus.REFUND_PENDING, BookingStatus.REFUNDED, BookingStatus.COMPLETED));
        ALLOWED.put(BookingStatus.REFUNDED, EnumSet.noneOf(BookingStatus.class));
    }

    public BookingStatus parse(String raw) {
        if (raw == null || raw.isBlank()) {
            throw new IllegalArgumentException("Booking status is required");
        }
        try {
            return BookingStatus.valueOf(raw.trim().toUpperCase());
        } catch (IllegalArgumentException ex) {
            throw new IllegalArgumentException("Unsupported booking status: " + raw);
        }
    }

    public boolean canTransition(BookingStatus from, BookingStatus to) {
        if (from == to) return true;
        return ALLOWED.getOrDefault(from, EnumSet.noneOf(BookingStatus.class)).contains(to);
    }

    public void validateTransition(BookingStatus from, BookingStatus to) {
        if (!canTransition(from, to)) {
            throw new IllegalStateException("Invalid booking status transition: " + from + " -> " + to);
        }
    }
}
