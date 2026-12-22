import '../database/local/servia_database.dart';

/// Notifications, support tickets and local booking chat.
abstract class SupportRepository {
  Future<List<Map<String, Object?>>> notifications({int? userId, String? role});
  Future<void> markNotificationRead(String id);
  Future<void> markAllNotificationsRead(int userId);

  Future<String> createTicket({
    required String id,
    int? userId,
    String? bookingId,
    required String subject,
    required String category,
    required String description,
  });
  Future<List<Map<String, Object?>>> tickets({int? userId});
  Future<void> updateTicketStatus(String id, String status);
  Future<void> addMessage({
    required String id,
    required String ticketId,
    required String senderRole,
    required String message,
  });
  Future<List<Map<String, Object?>>> messages(String ticketId);

  Future<Map<String, Object?>> getOrCreateConversation({
    required String bookingId,
    required int customerUserId,
    required int providerUserId,
  });
  Future<void> sendChatMessage({
    required String conversationId,
    required int senderUserId,
    required String senderRole,
    required String message,
  });
  Future<List<Map<String, Object?>>> chatMessages(String conversationId);
  Future<void> markChatRead(String conversationId, int readerUserId);

  Future<void> createSos({
    int? userId,
    String? bookingId,
    required String type,
    required String description,
  });
  Future<List<Map<String, Object?>>> sosReports();
  Future<void> updateSosStatus(String id, String status);
}

class SqliteSupportRepository implements SupportRepository {
  final ServiaDatabase _db;
  const SqliteSupportRepository(this._db);

  @override
  Future<List<Map<String, Object?>>> notifications(
          {int? userId, String? role}) =>
      _db.getNotifications(userId: userId, role: role);
  @override
  Future<void> markNotificationRead(String id) => _db.markNotificationRead(id);
  @override
  Future<void> markAllNotificationsRead(int userId) =>
      _db.markAllNotificationsRead(userId);

  @override
  Future<String> createTicket({
    required String id,
    int? userId,
    String? bookingId,
    required String subject,
    required String category,
    required String description,
  }) =>
      _db.createSupportTicket(
        id: id,
        userId: userId,
        bookingId: bookingId,
        subject: subject,
        category: category,
        description: description,
      );
  @override
  Future<List<Map<String, Object?>>> tickets({int? userId}) =>
      _db.supportTickets(userId: userId);
  @override
  Future<void> updateTicketStatus(String id, String status) =>
      _db.updateTicketStatus(id, status);
  @override
  Future<void> addMessage({
    required String id,
    required String ticketId,
    required String senderRole,
    required String message,
  }) =>
      _db.addSupportMessage(
          id: id, ticketId: ticketId, senderRole: senderRole, message: message);
  @override
  Future<List<Map<String, Object?>>> messages(String ticketId) =>
      _db.supportMessages(ticketId);

  @override
  Future<Map<String, Object?>> getOrCreateConversation({
    required String bookingId,
    required int customerUserId,
    required int providerUserId,
  }) =>
      _db.getOrCreateConversation(
          bookingId: bookingId,
          customerUserId: customerUserId,
          providerUserId: providerUserId);
  @override
  Future<void> sendChatMessage({
    required String conversationId,
    required int senderUserId,
    required String senderRole,
    required String message,
  }) =>
      _db.sendChatMessage(
          conversationId: conversationId,
          senderUserId: senderUserId,
          senderRole: senderRole,
          message: message);
  @override
  Future<List<Map<String, Object?>>> chatMessages(String conversationId) =>
      _db.getChatMessages(conversationId);
  @override
  Future<void> markChatRead(String conversationId, int readerUserId) =>
      _db.markChatRead(conversationId, readerUserId);

  @override
  Future<void> createSos({
    int? userId,
    String? bookingId,
    required String type,
    required String description,
  }) =>
      _db.createSos(
          userId: userId,
          bookingId: bookingId,
          type: type,
          description: description);
  @override
  Future<List<Map<String, Object?>>> sosReports() => _db.getSosReports();
  @override
  Future<void> updateSosStatus(String id, String status) =>
      _db.updateSosStatus(id, status);
}
