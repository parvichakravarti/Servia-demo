import '../database/local/servia_database.dart';

/// Booking lifecycle, assignment and review operations.
abstract class BookingRepository {
  Future<String> create({
    required int? customerUserId,
    required String customerName,
    required String customerPhone,
    required String serviceId,
    required String serviceName,
    required String categoryName,
    required double price,
    required double discountAmount,
    required double taxAmount,
    required double totalAmount,
    String? addressId,
    required String addressText,
    required String scheduledDate,
    required String scheduledSlot,
    String? instructions,
    String? couponCode,
    String? paymentMethod,
  });

  Future<List<Map<String, Object?>>> list({
    int? customerUserId,
    int? providerUserId,
    String? status,
  });

  Future<Map<String, Object?>?> byId(String id);

  Future<String?> updateStatus({
    required String bookingId,
    required String status,
    String? note,
    String actorRole = 'system',
    int? actorUserId,
  });

  Future<String?> cancel(String bookingId,
      {required String reason, required String actorRole, int? actorUserId});

  Future<String?> reschedule({
    required String bookingId,
    required String newDate,
    required String newSlot,
    required String actorRole,
    int? actorUserId,
  });

  Future<List<Map<String, Object?>>> timeline(String bookingId);

  Future<Map<String, Object?>?> autoAssign(String bookingId,
      {int? excludeProviderUserId});

  Future<String?> rejectJob({
    required String bookingId,
    required int providerUserId,
    required String reason,
  });

  Future<String?> manualAssign({
    required String bookingId,
    required int providerUserId,
    required int adminUserId,
  });

  Future<void> addPhoto({
    required String bookingId,
    required String phase,
    required String localPath,
  });
  Future<List<Map<String, Object?>>> photos(String bookingId);
  Future<bool> verifyOtp(String bookingId, String otp);

  Future<void> createReview({
    required String id,
    required String bookingId,
    required int rating,
    String? comment,
    int? customerUserId,
    int? providerUserId,
  });
  Future<List<Map<String, Object?>>> reviews(
      {int? providerUserId, int? customerUserId});
}

class SqliteBookingRepository implements BookingRepository {
  final ServiaDatabase _db;
  const SqliteBookingRepository(this._db);

  @override
  Future<String> create({
    required int? customerUserId,
    required String customerName,
    required String customerPhone,
    required String serviceId,
    required String serviceName,
    required String categoryName,
    required double price,
    required double discountAmount,
    required double taxAmount,
    required double totalAmount,
    String? addressId,
    required String addressText,
    required String scheduledDate,
    required String scheduledSlot,
    String? instructions,
    String? couponCode,
    String? paymentMethod,
  }) =>
      _db.createBookingV2(
        customerUserId: customerUserId,
        customerName: customerName,
        customerPhone: customerPhone,
        serviceId: serviceId,
        serviceName: serviceName,
        categoryName: categoryName,
        price: price,
        discountAmount: discountAmount,
        taxAmount: taxAmount,
        totalAmount: totalAmount,
        addressId: addressId,
        addressText: addressText,
        scheduledDate: scheduledDate,
        scheduledSlot: scheduledSlot,
        instructions: instructions,
        couponCode: couponCode,
        paymentMethod: paymentMethod,
      );

  @override
  Future<List<Map<String, Object?>>> list({
    int? customerUserId,
    int? providerUserId,
    String? status,
  }) =>
      _db.getBookings(
          customerUserId: customerUserId,
          providerUserId: providerUserId,
          status: status);

  @override
  Future<Map<String, Object?>?> byId(String id) => _db.getBookingById(id);

  @override
  Future<String?> updateStatus({
    required String bookingId,
    required String status,
    String? note,
    String actorRole = 'system',
    int? actorUserId,
  }) =>
      _db.updateBookingStatusV2(
        bookingId: bookingId,
        status: status,
        note: note,
        actorRole: actorRole,
        actorUserId: actorUserId,
      );

  @override
  Future<String?> cancel(String bookingId,
          {required String reason,
          required String actorRole,
          int? actorUserId}) =>
      _db.cancelBooking(bookingId,
          reason: reason, actorRole: actorRole, actorUserId: actorUserId);

  @override
  Future<String?> reschedule({
    required String bookingId,
    required String newDate,
    required String newSlot,
    required String actorRole,
    int? actorUserId,
  }) =>
      _db.rescheduleBooking(
        bookingId: bookingId,
        newDate: newDate,
        newSlot: newSlot,
        actorRole: actorRole,
        actorUserId: actorUserId,
      );

  @override
  Future<List<Map<String, Object?>>> timeline(String bookingId) =>
      _db.bookingTimeline(bookingId);

  @override
  Future<Map<String, Object?>?> autoAssign(String bookingId,
          {int? excludeProviderUserId}) =>
      _db.autoAssignProvider(bookingId,
          excludeProviderUserId: excludeProviderUserId);

  @override
  Future<String?> rejectJob({
    required String bookingId,
    required int providerUserId,
    required String reason,
  }) =>
      _db.rejectJobByProvider(
          bookingId: bookingId, providerUserId: providerUserId, reason: reason);

  @override
  Future<String?> manualAssign({
    required String bookingId,
    required int providerUserId,
    required int adminUserId,
  }) =>
      _db.manualAssignProvider(
          bookingId: bookingId,
          providerUserId: providerUserId,
          adminUserId: adminUserId);

  @override
  Future<void> addPhoto({
    required String bookingId,
    required String phase,
    required String localPath,
  }) =>
      _db.addBookingPhoto(
          bookingId: bookingId, phase: phase, localPath: localPath);
  @override
  Future<List<Map<String, Object?>>> photos(String bookingId) =>
      _db.getBookingPhotos(bookingId);
  @override
  Future<bool> verifyOtp(String bookingId, String otp) =>
      _db.verifyBookingOtp(bookingId, otp);

  @override
  Future<void> createReview({
    required String id,
    required String bookingId,
    required int rating,
    String? comment,
    int? customerUserId,
    int? providerUserId,
  }) =>
      _db.createReview(
        id: id,
        bookingId: bookingId,
        rating: rating,
        comment: comment,
        customerUserId: customerUserId,
        providerUserId: providerUserId,
      );

  @override
  Future<List<Map<String, Object?>>> reviews(
          {int? providerUserId, int? customerUserId}) =>
      _db.getReviews(
          providerUserId: providerUserId, customerUserId: customerUserId);
}
