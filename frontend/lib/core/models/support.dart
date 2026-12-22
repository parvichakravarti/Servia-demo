double _d(Object? v) => (v as num?)?.toDouble() ?? 0;
int _i(Object? v) => (v as num?)?.toInt() ?? 0;

class SupportTicket {
  final String id;
  final int? userId;
  final String? bookingId;
  final String subject;
  final String category;
  final String description;
  final String priority;
  final String status;
  final String createdAt;
  final String updatedAt;

  const SupportTicket({
    required this.id,
    this.userId,
    this.bookingId,
    required this.subject,
    this.category = 'General',
    this.description = '',
    this.priority = 'NORMAL',
    this.status = 'OPEN',
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isClosed => status == 'CLOSED';

  factory SupportTicket.fromMap(Map<String, Object?> m) => SupportTicket(
        id: '${m['id'] ?? ''}',
        userId: (m['user_id'] as num?)?.toInt(),
        bookingId: m['booking_id']?.toString(),
        subject: '${m['subject'] ?? ''}',
        category: '${m['category'] ?? 'General'}',
        description: '${m['description'] ?? ''}',
        priority: '${m['priority'] ?? 'NORMAL'}',
        status: '${m['status'] ?? 'OPEN'}',
        createdAt: '${m['created_at'] ?? ''}',
        updatedAt: '${m['updated_at'] ?? ''}',
      );
}

class SupportMessage {
  final String id;
  final String ticketId;
  final String senderRole;
  final String message;
  final String createdAt;

  const SupportMessage({
    required this.id,
    required this.ticketId,
    required this.senderRole,
    required this.message,
    required this.createdAt,
  });

  factory SupportMessage.fromMap(Map<String, Object?> m) => SupportMessage(
        id: '${m['id'] ?? ''}',
        ticketId: '${m['ticket_id'] ?? ''}',
        senderRole: '${m['sender_role'] ?? ''}',
        message: '${m['message'] ?? ''}',
        createdAt: '${m['created_at'] ?? ''}',
      );
}

class AppNotification {
  final String id;
  final int? userId;
  final String? role;
  final String title;
  final String body;
  final String type;
  final String? data;
  final bool isRead;
  final String createdAt;

  const AppNotification({
    required this.id,
    this.userId,
    this.role,
    required this.title,
    required this.body,
    this.type = 'general',
    this.data,
    this.isRead = false,
    this.createdAt = '',
  });

  factory AppNotification.fromMap(Map<String, Object?> m) => AppNotification(
        id: '${m['id'] ?? ''}',
        userId: (m['user_id'] as num?)?.toInt(),
        role: m['role']?.toString(),
        title: '${m['title'] ?? ''}',
        body: '${m['body'] ?? ''}',
        type: '${m['type'] ?? 'general'}',
        data: m['data']?.toString(),
        isRead: _i(m['is_read']) == 1,
        createdAt: '${m['created_at'] ?? ''}',
      );
}

/// Local-only SOS report. No emergency service is contacted.
class SosReport {
  final String id;
  final int? userId;
  final String? bookingId;
  final String type;
  final String description;
  final String status;
  final String createdAt;

  const SosReport({
    required this.id,
    this.userId,
    this.bookingId,
    required this.type,
    this.description = '',
    this.status = 'OPEN',
    this.createdAt = '',
  });

  factory SosReport.fromMap(Map<String, Object?> m) => SosReport(
        id: '${m['id'] ?? ''}',
        userId: (m['user_id'] as num?)?.toInt(),
        bookingId: m['booking_id']?.toString(),
        type: '${m['type'] ?? ''}',
        description: '${m['description'] ?? ''}',
        status: '${m['status'] ?? 'OPEN'}',
        createdAt: '${m['created_at'] ?? ''}',
      );
}

double demoAmount(Object? v) => _d(v);
