import '../database/local/servia_database.dart';

/// Local-only demo payments, wallet top-ups and refund requests.
abstract class PaymentRepository {
  Future<String> saveDemoPayment({
    required String id,
    String? bookingId,
    required double amount,
    required String method,
    required bool succeeded,
    String? userIdNote,
  });
  Future<List<Map<String, Object?>>> history({int? userId});
  Future<String> topUpDemoWallet(
      {required int userId, required double amount, String method});
  Future<double> walletBalance(int userId);
  Future<String?> requestRefund({
    required String paymentId,
    required double amount,
    required String reason,
  });
  Future<List<Map<String, Object?>>> customerRefunds(int userId);
  Future<List<Map<String, Object?>>> refunds({String? status});
  Future<String?> updateRefundStatus(String id, String status,
      {String? adminNote, int? adminUserId});
}

class SqlitePaymentRepository implements PaymentRepository {
  final ServiaDatabase _db;
  const SqlitePaymentRepository(this._db);

  @override
  Future<String> saveDemoPayment({
    required String id,
    String? bookingId,
    required double amount,
    required String method,
    required bool succeeded,
    String? userIdNote,
  }) =>
      _db.saveDemoPayment(
        id: id,
        bookingId: bookingId,
        amount: amount,
        method: method,
        succeeded: succeeded,
        userIdNote: userIdNote,
      );

  @override
  Future<List<Map<String, Object?>>> history({int? userId}) =>
      _db.paymentHistory(userId: userId);

  @override
  Future<String> topUpDemoWallet(
          {required int userId,
          required double amount,
          String method = 'Demo Wallet'}) =>
      _db.topUpDemoWallet(userId: userId, amount: amount, method: method);

  @override
  Future<double> walletBalance(int userId) => _db.getDemoWalletBalance(userId);

  @override
  Future<String?> requestRefund({
    required String paymentId,
    required double amount,
    required String reason,
  }) =>
      _db.requestRefund(paymentId: paymentId, amount: amount, reason: reason);

  @override
  Future<List<Map<String, Object?>>> customerRefunds(int userId) =>
      _db.getCustomerRefunds(userId);

  @override
  Future<List<Map<String, Object?>>> refunds({String? status}) =>
      _db.getRefunds(status: status);

  @override
  Future<String?> updateRefundStatus(String id, String status,
          {String? adminNote, int? adminUserId}) =>
      _db.updateRefundStatus(id, status,
          adminNote: adminNote, adminUserId: adminUserId);
}
