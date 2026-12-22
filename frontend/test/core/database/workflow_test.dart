import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servia/core/database/local/servia_database.dart';
import 'package:servia/core/models/models.dart';
import 'package:servia/core/providers/repository_providers.dart';
import 'package:servia/core/providers/session_provider.dart';
import 'package:servia/core/repositories/admin_repository.dart';
import 'package:servia/core/repositories/auth_repository.dart';
import 'package:servia/core/repositories/benefits_repository.dart';
import 'package:servia/core/repositories/booking_repository.dart';
import 'package:servia/core/repositories/catalog_repository.dart';
import 'package:servia/core/repositories/payment_repository.dart';
import 'package:servia/core/repositories/support_repository.dart';

import '../../helpers/test_db.dart';

void main() {
  late ServiaDatabase db;
  late ProviderContainer container;

  setUp(() async {
    db = await openTestDatabase();
    container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.closeForTests();
  });

  test('repositories are exposed through Riverpod interfaces', () {
    expect(container.read(authRepositoryProvider), isA<SqliteAuthRepository>());
    expect(container.read(catalogRepositoryProvider),
        isA<SqliteCatalogRepository>());
    expect(container.read(bookingRepositoryProvider),
        isA<SqliteBookingRepository>());
    expect(container.read(paymentRepositoryProvider),
        isA<SqlitePaymentRepository>());
    expect(container.read(supportRepositoryProvider),
        isA<SqliteSupportRepository>());
    expect(
        container.read(adminRepositoryProvider), isA<SqliteAdminRepository>());
    expect(container.read(benefitsRepositoryProvider),
        isA<SqliteBenefitsRepository>());
  });

  test(
      'end-to-end: registration, KYC approval, booking, assignment, OTP '
      'completion, demo payment, refund, invoice data, review, support, '
      'coupon and permissions', () async {
    final session = container.read(sessionProvider.notifier);
    final auth = container.read(authRepositoryProvider);
    final catalog = container.read(catalogRepositoryProvider);
    final bookings = container.read(bookingRepositoryProvider);
    final payments = container.read(paymentRepositoryProvider);
    final support = container.read(supportRepositoryProvider);
    final admin = container.read(adminRepositoryProvider);
    final benefits = container.read(benefitsRepositoryProvider);

    // --- Registration (no seeded demo accounts) ---
    expect(await auth.hasAdmin(), isFalse);
    expect(
      await auth.register(
        fullName: 'Root Admin',
        phone: '9000001001',
        email: 'root@servia.local',
        password: 'secret123',
        role: 'admin',
        username: 'root',
      ),
      isNull,
    );
    expect(await auth.hasAdmin(), isTrue);
    expect(
      await auth.register(
        fullName: 'Pro Provider',
        phone: '9000001002',
        email: 'pro@servia.local',
        password: 'secret123',
        role: 'provider',
        username: 'proprovider',
      ),
      isNull,
    );
    expect(
      await auth.register(
        fullName: 'Cara Customer',
        phone: '9000001003',
        email: 'cara@servia.local',
        password: 'secret123',
        role: 'customer',
        username: 'cara',
      ),
      isNull,
    );

    // --- Admin login through the Admin tab ---
    expect(
      await session.login('root', 'secret123', expectedRole: 'customer'),
      contains('registered as Admin'),
    );
    expect(container.read(sessionProvider).isLoggedIn, isFalse);
    expect(
      await session.login('root', 'secret123', expectedRole: 'admin'),
      isNull,
    );
    var state = container.read(sessionProvider);
    expect(state.isLoggedIn, isTrue);
    expect(state.role, 'admin');
    final adminId = state.userId!;

    // --- Admin KYC approval for provider ---
    var providers = await admin.providers();
    expect(providers.length, 1);
    final providerId = providers.first['id'] as int;
    expect(providers.first['verification_status'], 'PENDING');
    expect((await admin.stats())['pendingKyc'], 1);
    // A customer cannot approve KYC.
    expect(
      await admin.setProviderVerification(
          userId: providerId,
          status: 'APPROVED',
          note: 'KYC verified',
          adminUserId: 0),
      contains('Only an administrator'),
    );
    expect(
      await admin.setProviderVerification(
          userId: providerId,
          status: 'APPROVED',
          note: 'KYC verified',
          adminUserId: adminId),
      isNull,
    );
    expect((await admin.stats())['pendingKyc'], 0);
    expect(await admin.auditLogs(limit: 10), isNotEmpty);
    final recentLogs = await admin.auditLogs(limit: 5);
    expect(
        recentLogs.any((l) => l['action'] == 'provider_verification_APPROVED'),
        isTrue);

    await session.logout();
    expect(container.read(sessionProvider).isLoggedIn, isFalse);

    // --- Provider login through the Provider tab ---
    expect(
      await session.login('proprovider', 'secret123', expectedRole: 'customer'),
      contains('registered as Provider'),
    );
    expect(
      await session.login('9000001002', 'secret123', expectedRole: 'provider'),
      isNull,
    );
    expect(container.read(sessionProvider).role, 'provider');
    final providerSessionId = container.read(sessionProvider).userId!;
    expect(providerSessionId, providerId);
    // Provider availability + skill used for auto-assignment.
    await db.setProviderOnline(providerId, true);
    await db.addProviderSkill(
        userId: providerId,
        category: 'AC & Appliances',
        serviceName: 'AC Deep Cleaning & Service');
    await session.logout();

    // --- Customer login through the Customer tab ---
    expect(
      await session.login('cara', 'wrong-pass', expectedRole: 'customer'),
      'Invalid username/phone or password.',
    );
    expect(
      await session.login('cara', 'secret123', expectedRole: 'customer'),
      isNull,
    );
    state = container.read(sessionProvider);
    expect(state.role, 'customer');
    final customerId = state.userId!;

    // --- Catalog browsing & search ---
    final categories = await catalog.categories(activeOnly: true);
    expect(categories.length, 5);
    final services = await catalog.services(q: 'AC Deep');
    expect(services, isNotEmpty);
    final service = services.first;
    expect(service, isA<ServiceItem>());
    expect(service.price, greaterThan(0));

    // --- Coupon validation + quote calculation ---
    final couponResult =
        await catalog.validateCoupon('welcome50', service.price, customerId);
    expect(couponResult['ok'], 1);
    final discount = (couponResult['discount_amount'] as num).toDouble();
    expect(discount, 50.0);
    final quote =
        BookingQuote.calculate(price: service.price, discount: discount);
    expect(quote.tax, closeTo((service.price - 50) * 0.18, 0.0001));

    // --- Booking creation (auto-assigned to the skilled provider) ---
    final bookingId = await bookings.create(
      customerUserId: customerId,
      customerName: state.name,
      customerPhone: state.phone,
      serviceId: service.id,
      serviceName: service.name,
      categoryName: service.categoryName,
      price: quote.price,
      discountAmount: quote.discount,
      taxAmount: quote.tax,
      totalAmount: quote.total,
      addressText: '12 Test Street, Gurgaon',
      scheduledDate: '2099-01-01',
      scheduledSlot: '09:00 AM - 10:00 AM',
      instructions: 'Call before arriving',
      couponCode: 'WELCOME50',
      paymentMethod: 'UPI Demo',
    );
    await db.recordCouponUsage(
        code: 'WELCOME50',
        userId: customerId,
        bookingId: bookingId,
        discountAmount: discount);
    // Coupon per-customer limit is now reached.
    final reused =
        await catalog.validateCoupon('WELCOME50', service.price, customerId);
    expect(reused['ok'], 0);

    var booking = (await bookings.byId(bookingId))!;
    expect(booking['status'], 'ASSIGNED');
    expect(booking['provider_user_id'], providerId);
    expect(booking['total_amount'], closeTo(quote.total, 0.0001));
    final myBookings = await bookings.list(customerUserId: customerId);
    expect(myBookings.length, 1);

    // --- Provider accepts and completes with OTP ---
    await session.logout();
    expect(
      await session.login('proprovider', 'secret123', expectedRole: 'provider'),
      isNull,
    );
    final providerJobs = await bookings.list(providerUserId: providerId);
    expect(providerJobs.length, 1);
    expect(
      await bookings.updateStatus(
          bookingId: bookingId,
          status: 'COMPLETED',
          actorRole: 'provider',
          actorUserId: providerId),
      contains('Cannot change status from ASSIGNED to COMPLETED'),
    );
    expect(
      await bookings.updateStatus(
          bookingId: bookingId,
          status: 'ACCEPTED',
          note: 'Accepted by provider',
          actorRole: 'provider',
          actorUserId: providerId),
      isNull,
    );
    expect(
      await bookings.updateStatus(
          bookingId: bookingId,
          status: 'ARRIVED',
          actorRole: 'provider',
          actorUserId: providerId),
      isNull,
    );
    expect(
      await bookings.updateStatus(
          bookingId: bookingId,
          status: 'IN_PROGRESS',
          actorRole: 'provider',
          actorUserId: providerId),
      isNull,
    );
    booking = (await bookings.byId(bookingId))!;
    final otp = '${booking['otp_code']}';
    expect(await bookings.verifyOtp(bookingId, '9999'), isFalse);
    expect(await bookings.verifyOtp(bookingId, otp), isTrue);
    expect(
      await bookings.updateStatus(
          bookingId: bookingId,
          status: 'COMPLETED',
          note: 'Job completed',
          actorRole: 'provider',
          actorUserId: providerId),
      isNull,
    );
    booking = (await bookings.byId(bookingId))!;
    expect(booking['status'], 'COMPLETED');
    final timeline = await bookings.timeline(bookingId);
    expect(timeline.length, 6);

    // --- Demo payment (local simulation only) ---
    final paymentId = db.newId();
    final paymentRef = await payments.saveDemoPayment(
      id: paymentId,
      bookingId: bookingId,
      amount: quote.total,
      method: 'UPI Demo',
      succeeded: true,
    );
    expect(paymentRef, startsWith('SERVIA-DEMO-'));
    booking = (await bookings.byId(bookingId))!;
    expect(booking['payment_status'], 'PAID');
    final history = await payments.history(userId: customerId);
    expect(history.length, 1);
    expect(history.first['reference'], paymentRef);

    // --- Loyalty + provider earnings derived from real booking data ---
    final earnedPoints = LoyaltyRules.pointsForBooking(quote.total);
    expect(earnedPoints, greaterThan(0));
    expect(await benefits.loyaltyPoints(customerId), earnedPoints);
    final earnings = await db.getProviderEarnings(providerId);
    expect(earnings.length, 1);
    expect((earnings.first['net_amount'] as num).toDouble(),
        closeTo(quote.total * 0.85, 0.0001));

    // --- Wallet top-up and balance ---
    final topUpRef = await payments.topUpDemoWallet(
        userId: customerId, amount: 500, method: 'UPI Demo');
    expect(topUpRef, startsWith('SERVIA-DEMO-WALLET-'));
    expect(await payments.walletBalance(customerId), 500);

    // --- Customer requests refund, admin approves it ---
    await session.logout();
    await session.login('cara', 'secret123', expectedRole: 'customer');
    expect(
      await payments.requestRefund(
          paymentId: paymentId, amount: 100, reason: 'Partial demo refund'),
      isNull,
    );
    expect(
      await payments.requestRefund(
          paymentId: paymentId, amount: 100, reason: 'Duplicate'),
      contains('already PENDING'),
    );
    var customerRefunds = await payments.customerRefunds(customerId);
    expect(customerRefunds.length, 1);
    final refundId = '${customerRefunds.first['id']}';
    // Customers cannot approve their own refunds.
    expect(
      await payments.updateRefundStatus(refundId, 'APPROVED',
          adminNote: 'self', adminUserId: customerId),
      contains('Only an administrator'),
    );
    await session.logout();
    await session.login('root', 'secret123', expectedRole: 'admin');
    expect(
        await payments.updateRefundStatus(refundId, 'APPROVED',
            adminNote: 'Approved demo refund', adminUserId: adminId),
        isNull);
    final pendingRefunds = await payments.refunds(status: 'PENDING');
    expect(pendingRefunds, isEmpty);
    expect((await payments.refunds()).first['status'], 'APPROVED');

    // --- Review and provider rating update ---
    await session.logout();
    await session.login('cara', 'secret123', expectedRole: 'customer');
    await bookings.createReview(
      id: db.newId(),
      bookingId: bookingId,
      rating: 5,
      comment: 'Excellent service',
      customerUserId: customerId,
      providerUserId: providerId,
    );
    final reviews = await bookings.reviews(providerUserId: providerId);
    expect(reviews.length, 1);
    expect(reviews.first['rating'], 5);
    expect((await admin.providers()).first['rating'], 5.0);

    // --- Support ticket conversation with admin reply ---
    final ticketId = await support.createTicket(
      id: db.newId(),
      userId: customerId,
      bookingId: bookingId,
      subject: 'Invoice question',
      category: 'Billing',
      description: 'Please share a copy of the invoice.',
    );
    await support.addMessage(
        id: db.newId(),
        ticketId: ticketId,
        senderRole: 'customer',
        message: 'Any update?');
    final messagesBefore = await support.messages(ticketId);
    expect(messagesBefore.length, 1);
    // Customer notifications include the refund approval and review updates.
    final customerNotes =
        await support.notifications(userId: customerId, role: 'customer');
    expect(customerNotes.any((n) => n['title'] == 'Refund APPROVED'), isTrue);

    await session.logout();
    await session.login('root', 'secret123', expectedRole: 'admin');
    await support.addMessage(
        id: db.newId(),
        ticketId: ticketId,
        senderRole: 'admin',
        message: 'Invoice is attached to your booking.');
    await support.updateTicketStatus(ticketId, 'CLOSED');
    final tickets = await support.tickets(userId: customerId);
    expect(tickets.first['status'], 'CLOSED');
    expect((await support.messages(ticketId)).length, 2);

    // --- Booking chat between customer and provider ---
    final conversation = await support.getOrCreateConversation(
      bookingId: bookingId,
      customerUserId: customerId,
      providerUserId: providerId,
    );
    await support.sendChatMessage(
      conversationId: '${conversation['id']}',
      senderUserId: providerId,
      senderRole: 'provider',
      message: 'Thank you for the review!',
    );
    final chat = await support.chatMessages('${conversation['id']}');
    expect(chat.length, 1);

    // --- Admin analytics derived from actual DB rows ---
    final stats = await admin.stats();
    expect(stats['totalCustomers'], 1);
    expect(stats['totalProviders'], 1);
    expect(stats['totalBookings'], 1);
    expect(stats['completedBookings'], 1);
    expect(
        (stats['demoRevenue'] as num).toDouble(), closeTo(quote.total, 0.0001),
        reason: 'wallet top-ups must not count as demo revenue');
    expect((stats['refundAmount'] as num).toDouble(), 100.0);
    final byStatus = await admin.bookingStatusCounts();
    expect(byStatus.first['status'], 'COMPLETED');
    final revenueByDay = await admin.revenueByDay();
    expect(revenueByDay.length, 1);
    expect((revenueByDay.first['total'] as num).toDouble(),
        closeTo(quote.total, 0.0001));
    final topServices = await admin.topServices();
    expect(topServices.first['service_name'], service.name);
    final logs = await admin.auditLogs(limit: 100);
    expect(logs.any((l) => l['action'] == 'refund_approved'), isTrue);
    expect(logs.any((l) => l['action'] == 'booking_status_COMPLETED'), isTrue);
    final export = await admin.exportData();
    expect(export.containsKey('exported_at'), isTrue);
    expect(export.containsKey('users'), isTrue);
    expect((export['users'] as List), isNotEmpty);

    // --- Admin account creation through repository (admin only) ---
    expect(
      await auth.adminCreateUser(
        adminUserId: customerId,
        fullName: 'Blocked Attempt',
        phone: '9000001009',
        email: '',
        password: 'secret123',
        role: 'customer',
        username: 'blocked',
      ),
      contains('Only an administrator'),
    );

    // --- Logout clears local session state ---
    await session.logout();
    expect(container.read(sessionProvider).isLoggedIn, isFalse);
    expect(container.read(sessionProvider).userId, isNull);
  });
}
