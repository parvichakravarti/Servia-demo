import 'package:flutter_test/flutter_test.dart';
import 'package:servia/core/models/models.dart';

void main() {
  group('BookingQuote', () {
    test('adds 18% tax on price minus discount', () {
      final q = BookingQuote.calculate(price: 599, discount: 50);
      expect(q.taxableAmount, 549);
      expect(q.tax, closeTo(98.82, 0.0001));
      expect(q.total, closeTo(647.82, 0.0001));
    });

    test('no discount keeps full price taxable', () {
      final q = BookingQuote.calculate(price: 1000);
      expect(q.discount, 0);
      expect(q.tax, closeTo(180, 0.0001));
      expect(q.total, closeTo(1180, 0.0001));
    });

    test('clamps discount above price and negative inputs', () {
      final over = BookingQuote.calculate(price: 200, discount: 500);
      expect(over.discount, 200);
      expect(over.taxableAmount, 0);
      expect(over.tax, 0);
      expect(over.total, 0);

      final negative = BookingQuote.calculate(price: -100, discount: -20);
      expect(negative.price, 0);
      expect(negative.discount, 0);
      expect(negative.total, 0);
    });

    test('custom tax rate is respected', () {
      final q = BookingQuote.calculate(price: 100, discount: 20, taxRate: 0.1);
      expect(q.tax, closeTo(8, 0.0001));
      expect(q.total, closeTo(88, 0.0001));
    });
  });

  group('Coupon', () {
    Coupon coupon({
      String type = 'FLAT',
      double value = 50,
      double? max,
    }) =>
        Coupon(
          id: 'c1',
          code: 'TEST',
          discountType: type,
          discountValue: value,
          maxDiscount: max,
        );

    test('flat discount never exceeds booking amount', () {
      expect(coupon(value: 50).discountFor(300), 50);
      expect(coupon(value: 500).discountFor(300), 300);
      expect(coupon(value: 50).discountFor(0), 0);
      expect(coupon(value: -10).discountFor(300), 0);
    });

    test('percent discount respects max cap', () {
      final c = coupon(type: 'PERCENT', value: 10, max: 200);
      expect(c.discountFor(1000), closeTo(100, 0.0001));
      expect(c.discountFor(5000), 200);
      expect(c.discountFor(100), closeTo(10, 0.0001));
    });

    test('percent without cap is bounded by amount', () {
      final c = coupon(type: 'PERCENT', value: 150);
      expect(c.discountFor(200), 200);
    });

    test('fromMap / toMap round trip', () {
      final c = Coupon.fromMap({
        'id': 'x',
        'code': 'SAVE20',
        'title': 'Save 20',
        'discount_type': 'PERCENT',
        'discount_value': 20.0,
        'min_booking_amount': 499.0,
        'max_discount': 150.0,
        'used_count': 3,
        'is_active': 1,
      });
      expect(c.code, 'SAVE20');
      expect(c.discountFor(1000), 150);
      expect(c.toMap()['discount_type'], 'PERCENT');
      expect(c.toMap()['is_active'], 1);
    });
  });

  group('LoyaltyRules', () {
    test('awards 1 point per Rs.10 spent, floored', () {
      expect(LoyaltyRules.pointsForBooking(647.82), 64);
      expect(LoyaltyRules.pointsForBooking(999.99), 99);
      expect(LoyaltyRules.pointsForBooking(10), 1);
      expect(LoyaltyRules.pointsForBooking(9.99), 0);
      expect(LoyaltyRules.pointsForBooking(0), 0);
      expect(LoyaltyRules.pointsForBooking(-50), 0);
    });

    test('loyalty entry signed points depend on type', () {
      const credit =
          LoyaltyEntry(id: '1', userId: 1, points: 20, type: 'CREDIT');
      const debit = LoyaltyEntry(id: '2', userId: 1, points: 5, type: 'DEBIT');
      expect(credit.signedPoints, 20);
      expect(debit.signedPoints, -5);
      expect(
          LoyaltyEntry.fromMap({'id': '3', 'user_id': 2, 'points': 7})
              .signedPoints,
          7);
    });
  });

  group('Models', () {
    test('AppUser flags and role helpers', () {
      final u = AppUser.fromMap({
        'id': 5,
        'full_name': 'Asha',
        'phone': '9000000000',
        'email': 'a@b.co',
        'role': 'customer',
        'username': 'asha',
        'is_active': 1,
        'is_blocked': 0,
      });
      expect(u.isCustomer, isTrue);
      expect(u.isAdmin, isFalse);
      expect(u.isProvider, isFalse);
      expect(u.toMap()['username'], 'asha');
    });

    test('Booking helpers', () {
      final b = Booking.fromMap({
        'id': 'b1',
        'booking_number': 'SRV-000001',
        'customer_name': 'Asha',
        'service_id': 'svc-ac',
        'service_name': 'AC service',
        'category_name': 'AC',
        'price': 599,
        'discount_amount': 50,
        'tax_amount': 98.82,
        'total_amount': 647.82,
        'scheduled_date': '2099-01-01',
        'scheduled_slot': '09:00',
        'status': 'ACCEPTED',
        'payment_status': 'PAID',
        'reschedule_count': 2,
      });
      expect(b.isActive, isTrue);
      expect(b.isPaid, isTrue);
      expect(b.canCancel, isTrue);
      expect(b.canReschedule, isFalse);
      final done = Booking.fromMap({
        ...{
          'id': 'b2',
          'booking_number': 'SRV-000002',
          'customer_name': 'Asha',
          'service_id': 'svc-ac',
          'service_name': 'AC service',
          'category_name': 'AC',
          'price': 100,
          'total_amount': 118,
          'scheduled_date': '2099-01-01',
          'scheduled_slot': '09:00',
        },
        'status': 'COMPLETED',
      });
      expect(done.isActive, isFalse);
      expect(done.canCancel, isFalse);
      expect(done.canReschedule, isFalse);
    });

    test('ServiceItem parses inclusions', () {
      final s = ServiceItem.fromMap({
        'id': 'svc-ac',
        'category_id': 'cat-ac',
        'category_name': 'AC & Appliances',
        'name': 'AC service',
        'price': 599.0,
        'inclusions': 'Filter wash, coil cleaning ,, performance check',
      });
      expect(s.inclusionList,
          ['Filter wash', 'coil cleaning', 'performance check']);
      expect(s.toMap()['category_name'], 'AC & Appliances');
    });

    test('DemoPayment and RefundRequest helpers', () {
      final wallet = DemoPayment.fromMap({
        'id': 'p1',
        'booking_id': 'wallet:7',
        'amount': 500.0,
        'method': 'UPI (wallet top-up)',
        'status': 'SUCCESS',
        'reference': 'SERVIA-DEMO-WALLET-1',
      });
      expect(wallet.isWalletTopUp, isTrue);
      expect(wallet.isSuccess, isTrue);
      final refund = RefundRequest.fromMap({
        'id': 'r1',
        'payment_id': 'p1',
        'amount': 200.0,
        'status': 'PENDING',
      });
      expect(refund.isPending, isTrue);
      expect(refund.isApproved, isFalse);
    });

    test('ProviderProfile and ProviderEarning', () {
      final pending = ProviderProfile.fromMap({
        'user_id': 9,
        'display_name': 'Pro',
        'verification_status': 'PENDING',
        'is_available': 1,
      });
      expect(pending.isApproved, isFalse);
      expect(pending.canReceiveJobs, isFalse);
      final approved = ProviderProfile.fromMap({
        'user_id': 9,
        'display_name': 'Pro',
        'verification_status': 'APPROVED',
        'is_available': 1,
        'rating': 4.5,
      });
      expect(approved.canReceiveJobs, isTrue);
      expect(approved.rating, 4.5);
      final earning = ProviderEarning.fromMap({
        'id': 'e1',
        'provider_user_id': 9,
        'booking_id': 'b1',
        'amount': 1000.0,
        'commission_amount': 150.0,
        'net_amount': 850.0,
      });
      expect(earning.netAmount, 850);
      expect(ProviderEarning.commissionRate, 0.15);
    });
  });
}
