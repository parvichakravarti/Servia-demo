import 'package:flutter_test/flutter_test.dart';
import 'package:servia/core/validation/validators.dart';

void main() {
  group('Validators', () {
    test('fullName requires at least two characters and caps length', () {
      expect(Validators.fullName(''), isNotNull);
      expect(Validators.fullName(' A '), isNotNull);
      expect(Validators.fullName('Al'), isNull);
      expect(Validators.fullName('A' * 81), isNotNull);
      expect(Validators.fullName('  Asha Verma  '), isNull);
    });

    test('username rejects spaces, short and long values', () {
      expect(Validators.username(''), isNotNull);
      expect(Validators.username('ab'), isNotNull);
      expect(Validators.username('ab cd'), isNotNull);
      expect(Validators.username('a' * 31), isNotNull);
      expect(Validators.username('asha_01'), isNull);
    });

    test('phone requires 10-15 digits and ignores formatting', () {
      expect(Validators.phone(''), isNotNull);
      expect(Validators.phone('123456789'), isNotNull);
      expect(Validators.phone('1234567890123456'), isNotNull);
      expect(Validators.phone('98765 43210'), isNull);
      expect(Validators.phone('+91-9876543210'), isNull);
    });

    test('email is optional unless required', () {
      expect(Validators.email(''), isNull);
      expect(Validators.email('', required: true), isNotNull);
      expect(Validators.email('not-an-email'), isNotNull);
      expect(Validators.email('a@b'), isNotNull);
      expect(Validators.email('user@example.com'), isNull);
      expect(Validators.email(' user@example.co.in ', required: true), isNull);
    });

    test('password enforces minimum length', () {
      expect(Validators.password(''), isNotNull);
      expect(Validators.password('12345'), isNotNull);
      expect(Validators.password('123456'), isNull);
      expect(Validators.password('x' * 129), isNotNull);
    });

    test('login identifier is required', () {
      expect(Validators.loginIdentifier('   '), isNotNull);
      expect(Validators.loginIdentifier('cara'), isNull);
    });

    test('coupon code format', () {
      expect(Validators.couponCode(''), isNotNull);
      expect(Validators.couponCode('ab'), isNotNull);
      expect(Validators.couponCode('bad code'), isNotNull);
      expect(Validators.couponCode('WELCOME50'), isNull);
      expect(Validators.couponCode('servia-10'), isNull);
    });

    test('amount handles bounds and non numbers', () {
      expect(Validators.amount(''), isNotNull);
      expect(Validators.amount('abc'), isNotNull);
      expect(Validators.amount('NaN'), isNotNull);
      expect(Validators.amount('Infinity'), isNotNull);
      expect(Validators.amount('0'), isNotNull);
      expect(Validators.amount('5', min: 10), isNotNull);
      expect(Validators.amount('50', min: 10, max: 40), isNotNull);
      expect(Validators.amount('25', min: 10, max: 40), isNull);
    });

    test('address requires a complete address', () {
      expect(Validators.address('short'), isNotNull);
      expect(Validators.address('12 Test Street, Gurgaon'), isNull);
    });

    test('futureOrTodayDate accepts today and future, rejects past/invalid',
        () {
      final today = DateTime(2026, 12, 20);
      expect(Validators.futureOrTodayDate('', today: today), isNotNull);
      expect(
          Validators.futureOrTodayDate('not-a-date', today: today), isNotNull);
      expect(
          Validators.futureOrTodayDate('2026-12-19', today: today), isNotNull);
      expect(Validators.futureOrTodayDate('2026-12-20', today: today), isNull);
      expect(Validators.futureOrTodayDate('2027-01-05', today: today), isNull);
    });

    test('rating must be between 1 and 5', () {
      expect(Validators.rating(null), isNotNull);
      expect(Validators.rating(0), isNotNull);
      expect(Validators.rating(6), isNotNull);
      expect(Validators.rating(3), isNull);
    });

    test('support subject and message bounds', () {
      expect(Validators.supportSubject('abc'), isNotNull);
      expect(Validators.supportSubject('a' * 121), isNotNull);
      expect(Validators.supportSubject('Refund not received'), isNull);
      expect(Validators.supportMessage(' '), isNotNull);
      expect(Validators.supportMessage('x' * 2001), isNotNull);
      expect(Validators.supportMessage('Please help'), isNull);
    });
  });
}
