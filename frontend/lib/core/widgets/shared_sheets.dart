import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../providers/data_providers.dart';
import '../providers/session_provider.dart';
import '../utils/formatters.dart';
import 'growth_sheets.dart';
import 'servia_ui.dart';
part 'chat_panel_part.dart';
part 'support_panel_part.dart';

// ---------------------------------------------------------------------------
// Account dialogs (shared by customer / provider / admin)
// ---------------------------------------------------------------------------

Future<void> showEditAccountDialog(BuildContext context, WidgetRef ref) async {
  final s = ref.read(sessionProvider);
  final name = TextEditingController(text: s.name);
  final email = TextEditingController(text: s.email);
  final phone = TextEditingController(text: s.phone);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Edit account details'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(
                labelText: 'Full name',
                prefixIcon: Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.mail_outline),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Phone',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Save changes'),
        ),
      ],
    ),
  );
  if (ok != true || s.userId == null) return;
  if (name.text.trim().length < 2) {
    if (context.mounted) {
      showServiaSnack(context, 'Name must be at least 2 characters.',
          error: true);
    }
    return;
  }
  if (phone.text.trim().length < 7) {
    if (context.mounted) {
      showServiaSnack(context, 'Please enter a valid phone number.',
          error: true);
    }
    return;
  }
  try {
    await ref.read(dbProvider).updateProfile(
          userId: s.userId!,
          fullName: name.text.trim(),
          email: email.text.trim(),
          phone: phone.text.trim(),
        );
    await ref.read(sessionProvider.notifier).refresh();
    if (context.mounted) showServiaSnack(context, 'Account details updated.');
  } catch (e) {
    if (context.mounted) {
      showServiaSnack(context, 'Could not update profile: $e', error: true);
    }
  }
}

Future<void> showChangePasswordDialog(
    BuildContext context, WidgetRef ref) async {
  final oldC = TextEditingController();
  final newC = TextEditingController();
  final conf = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Change password'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: oldC,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Current password'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: newC,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'New password (min 6 chars)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: conf,
              obscureText: true,
              decoration:
                  const InputDecoration(labelText: 'Confirm new password'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Change password'),
        ),
      ],
    ),
  );
  if (ok != true) return;
  if (newC.text != conf.text || newC.text.length < 6) {
    if (context.mounted) {
      showServiaSnack(
          context, 'Passwords must match and be at least 6 characters.',
          error: true);
    }
    return;
  }
  final err = await ref.read(dbProvider).changePassword(
        userId: ref.read(sessionProvider).userId!,
        oldPassword: oldC.text,
        newPassword: newC.text,
      );
  if (context.mounted) {
    showServiaSnack(context, err ?? 'Password changed successfully.',
        error: err != null);
  }
}

// ---------------------------------------------------------------------------
// Notifications
// ---------------------------------------------------------------------------

Future<void> showNotificationsSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
      child: SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.7,
        child: const NotificationsPanel(),
      ),
    ),
  );
}

class NotificationsPanel extends ConsumerStatefulWidget {
  const NotificationsPanel({super.key});

  @override
  ConsumerState<NotificationsPanel> createState() => _NotificationsPanelState();
}

class _NotificationsPanelState extends ConsumerState<NotificationsPanel> {
  late Future<List<Map<String, Object?>>> _future;

  Future<List<Map<String, Object?>>> _load() {
    final s = ref.read(sessionProvider);
    return ref
        .read(dbProvider)
        .getNotifications(userId: s.userId, role: s.role);
  }

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  IconData _iconFor(String type) =>
      kNotificationTypeIcons[type] ?? Icons.notifications_none_rounded;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Notifications',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                ),
              ),
              IconButton(
                tooltip: 'Notification preferences',
                onPressed: () => showNotificationPreferencesSheet(context, ref),
                icon: const Icon(Icons.tune_rounded),
              ),
              IconButton(
                tooltip: 'Mark all read',
                onPressed: () async {
                  final s = ref.read(sessionProvider);
                  if (s.userId == null) return;
                  await ref
                      .read(dbProvider)
                      .markAllNotificationsRead(s.userId!);
                  ref.invalidate(notificationsProvider);
                  if (mounted) setState(() => _future = _load());
                },
                icon: const Icon(Icons.done_all_rounded),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: FutureBuilder<List<Map<String, Object?>>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final list = snap.data ?? [];
                if (list.isEmpty) {
                  return const EmptyState(
                    icon: Icons.notifications_off_outlined,
                    title: 'No notifications yet',
                    subtitle:
                        'Booking updates, chat messages, support replies and payment alerts will appear here.',
                  );
                }
                return ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final n = list[i];
                    final unread = n['is_read'] != 1;
                    return SoftCard(
                      padding: const EdgeInsets.all(12),
                      color: unread
                          ? scheme.primary.withValues(alpha: 0.07)
                          : scheme.surface,
                      onTap: () async {
                        await ref
                            .read(dbProvider)
                            .markNotificationRead('${n['id']}');
                        ref.invalidate(notificationsProvider);
                        if (mounted) setState(() => _future = _load());
                      },
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: scheme.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              _iconFor('${n['type']}'),
                              size: 18,
                              color: scheme.primary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${n['title']}',
                                        style: TextStyle(
                                          fontWeight: unread
                                              ? FontWeight.w900
                                              : FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    if (unread)
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          color: scheme.primary,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${n['body']}',
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 12.5,
                                    height: 1.35,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  fmtDate('${n['created_at']}'),
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Booking timeline + photos
// ---------------------------------------------------------------------------

Future<void> showTimelineSheet(
    BuildContext context, Map<String, Object?> booking,
    {bool showOtp = false}) {
  final db = ProviderScope.containerOf(context, listen: false).read(dbProvider);
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      initialChildSize: 0.78,
      maxChildSize: 0.94,
      minChildSize: 0.5,
      expand: false,
      builder: (ctx, controller) => FutureBuilder<List<dynamic>>(
        future: Future.wait([
          db.bookingTimeline('${booking['id']}'),
          db.getBookingPhotos('${booking['id']}'),
        ]),
        builder: (ctx, snap) {
          final timeline =
              (snap.data?[0] as List?)?.cast<Map<String, Object?>>() ??
                  const <Map<String, Object?>>[];
          final photos =
              (snap.data?[1] as List?)?.cast<Map<String, Object?>>() ??
                  const <Map<String, Object?>>[];
          return ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Booking #${booking['booking_number'] ?? shortId('${booking['id']}')}',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  StatusBadge('${booking['status']}'),
                ],
              ),
              const SizedBox(height: 10),
              SoftCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    DetailRow(
                      label: 'Service',
                      value: '${booking['service_name']}',
                      icon: Icons.home_repair_service_outlined,
                    ),
                    DetailRow(
                      label: 'Customer',
                      value:
                          '${booking['customer_name']} • ${booking['customer_phone']}',
                      icon: Icons.person_outline,
                    ),
                    DetailRow(
                      label: 'Provider',
                      value:
                          '${booking['provider_name'] ?? 'Not assigned yet'}',
                      icon: Icons.engineering_outlined,
                    ),
                    DetailRow(
                      label: 'Schedule',
                      value:
                          '${fmtDateShort('${booking['scheduled_date']}')} • ${booking['scheduled_slot']}',
                      icon: Icons.schedule_outlined,
                    ),
                    DetailRow(
                      label: 'Address',
                      value: '${booking['address_text']}',
                      icon: Icons.location_on_outlined,
                    ),
                    if ('${booking['instructions'] ?? ''}'.isNotEmpty)
                      DetailRow(
                        label: 'Notes',
                        value: '${booking['instructions']}',
                        icon: Icons.notes_outlined,
                      ),
                    if (showOtp &&
                        !['COMPLETED', 'CANCELLED', 'REJECTED']
                            .contains('${booking['status']}'))
                      DetailRow(
                        label: 'Start OTP',
                        value:
                            '${booking['otp_code'] ?? '-'}  (share with provider)',
                        icon: Icons.lock_clock_outlined,
                      ),
                    DetailRow(
                      label: 'Payment',
                      value:
                          '${booking['payment_status'] ?? 'PENDING'} • ${booking['payment_method'] ?? '-'}',
                      icon: Icons.payments_outlined,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Status timeline',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
              ),
              const SizedBox(height: 8),
              if (snap.connectionState == ConnectionState.waiting)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (snap.connectionState != ConnectionState.waiting &&
                  timeline.isEmpty)
                const Text('No timeline entries yet.'),
              ...timeline.asMap().entries.map((entry) {
                final t = entry.value;
                final isLast = entry.key == timeline.length - 1;
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Column(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: statusColor('${t['status']}'),
                              shape: BoxShape.circle,
                            ),
                          ),
                          if (!isLast)
                            Expanded(
                              child: Container(
                                width: 2,
                                margin: const EdgeInsets.symmetric(vertical: 2),
                                color: Theme.of(context)
                                    .colorScheme
                                    .outlineVariant,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      statusLabel('${t['status']}'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    fmtDate('${t['created_at']}'),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                              if ('${t['note'] ?? ''}'.isNotEmpty)
                                Text(
                                  '${t['note']}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                              if ('${t['actor_role'] ?? ''}'.isNotEmpty)
                                Text(
                                  'by ${t['actor_role']}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
              if (photos.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Text(
                  'Job photos / notes',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                ),
                const SizedBox(height: 8),
                ...photos.map(
                  (p) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.photo_camera_back_outlined),
                    title: Text('${p['phase']} • ${p['local_path']}'),
                    subtitle: Text(fmtDate('${p['created_at']}')),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Booking chat (customer <-> provider, persisted locally in SQLite)
// ---------------------------------------------------------------------------

Future<void> showChatSheet(
  BuildContext context, {
  required Map<String, Object?> booking,
  required bool asCustomer,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.8,
        child: ChatPanel(booking: booking, asCustomer: asCustomer),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Support panel sheet
// ---------------------------------------------------------------------------

Future<void> showSupportSheet(
  BuildContext context, {
  required String role,
  int? userId,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.82,
        child: SupportPanel(role: role, userId: userId),
      ),
    ),
  );
}
