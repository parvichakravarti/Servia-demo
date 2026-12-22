/// Shared, UI-independent form validation. Every validator returns `null`
/// when the value is valid, or a human readable error message.
class Validators {
  Validators._();

  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _couponPattern = RegExp(r'^[A-Za-z0-9_-]{3,24}$');

  static String? fullName(String? value) {
    final v = (value ?? '').trim();
    if (v.length < 2) return 'Enter your full name';
    if (v.length > 80) return 'Name is too long';
    return null;
  }

  static String? username(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Enter a username';
    if (v.length < 3) return 'Username must be at least 3 characters';
    if (v.contains(' ')) return 'Username cannot contain spaces';
    if (v.length > 30) return 'Username is too long';
    return null;
  }

  static String? phone(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 10) return 'Enter a valid phone number (10+ digits)';
    if (digits.length > 15) return 'Phone number is too long';
    return null;
  }

  static String? email(String? value, {bool required = false}) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return required ? 'Enter your email' : null;
    if (!_emailPattern.hasMatch(v)) return 'Enter a valid email';
    return null;
  }

  static String? password(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Enter a password';
    if (v.length < 6) return 'Password must be at least 6 characters';
    if (v.length > 128) return 'Password is too long';
    return null;
  }

  static String? loginIdentifier(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Enter username or phone';
    return null;
  }

  static String? couponCode(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Enter a coupon code';
    if (!_couponPattern.hasMatch(v)) return 'Enter a valid coupon code';
    return null;
  }

  /// Validates a money amount (top-up, refund, price, discount).
  static String? amount(String? value,
      {double min = 1, double? max, String label = 'Amount'}) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Enter $label';
    final parsed = double.tryParse(v);
    if (parsed == null || parsed.isNaN || parsed.isInfinite) {
      return 'Enter a valid $label';
    }
    if (parsed < min) return '$label must be at least $min';
    if (max != null && parsed > max) return '$label cannot exceed $max';
    return null;
  }

  static String? address(String? value) {
    final v = (value ?? '').trim();
    if (v.length < 8) return 'Enter a complete service address';
    return null;
  }

  /// Expects an ISO date (yyyy-mm-dd). Rejects dates before [today].
  static String? futureOrTodayDate(String? value, {DateTime? today}) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Choose a date';
    final parsed = DateTime.tryParse(v);
    if (parsed == null) return 'Enter a valid date (yyyy-mm-dd)';
    final now = today ?? DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final d = DateTime(parsed.year, parsed.month, parsed.day);
    if (d.isBefore(start)) return 'Date cannot be in the past';
    return null;
  }

  static String? rating(int? value) {
    if (value == null || value < 1 || value > 5) {
      return 'Choose a rating from 1 to 5';
    }
    return null;
  }

  static String? supportSubject(String? value) {
    final v = (value ?? '').trim();
    if (v.length < 4) return 'Enter a short subject';
    if (v.length > 120) return 'Subject is too long';
    return null;
  }

  static String? supportMessage(String? value) {
    final v = (value ?? '').trim();
    if (v.length < 2) return 'Enter a message';
    if (v.length > 2000) return 'Message is too long';
    return null;
  }
}
