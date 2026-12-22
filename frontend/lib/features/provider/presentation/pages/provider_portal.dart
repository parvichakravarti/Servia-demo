import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/local/servia_database.dart';
import '../../../../core/providers/data_providers.dart';
import '../../../../core/providers/session_provider.dart';
import '../../../../core/theme/servia_theme.dart';
import '../../../../core/utils/export_helper.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/pdf_service.dart';
import '../../../../core/widgets/growth_sheets.dart';
import '../../../../core/widgets/servia_ui.dart';
import '../../../../core/widgets/shared_sheets.dart';
part 'provider_widgets_part.dart';
part 'provider_growth_part.dart';

const _providerDestinations = [
  PortalDestination('Dashboard', Icons.dashboard_rounded),
  PortalDestination('Jobs', Icons.work_rounded),
  PortalDestination('Earnings', Icons.currency_rupee_rounded),
  PortalDestination('Profile', Icons.person_rounded),
];

class ProviderPortal extends ConsumerStatefulWidget {
  const ProviderPortal({super.key});

  @override
  ConsumerState<ProviderPortal> createState() => _ProviderPortalState();
}

class _ProviderPortalState extends ConsumerState<ProviderPortal> {
  int _index = 0;
  String _jobFilter = 'ALL';
  String _jobQuery = '';

  void _goTo(int index) => setState(() => _index = index);

  Future<void> _refreshAll() async {
    ref.invalidate(myBookingsProvider);
    ref.invalidate(notificationsProvider);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final Widget page;
    switch (_index) {
      case 0:
        page = _dashboardPage();
        break;
      case 1:
        page = _jobsPage();
        break;
      case 2:
        page = _earningsPage();
        break;
      default:
        page = _profilePage();
    }
    return PortalScaffold(
      roleLabel: 'Provider',
      userName: session.name,
      destinations: _providerDestinations,
      selectedIndex: _index,
      onSelected: _goTo,
      child: page,
    );
  }

  Widget _notificationsButton() {
    final notifsAsync = ref.watch(notificationsProvider);
    final list = notifsAsync.valueOrNull ?? const <Map<String, Object?>>[];
    final unread = list.where((n) => n['is_read'] != 1).length;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton.filledTonal(
          tooltip: 'Notifications',
          onPressed: () => showNotificationsSheet(context, ref),
          icon: const Icon(Icons.notifications_rounded),
        ),
        if (unread > 0)
          Positioned(right: -2, top: -2, child: CountBadge(count: unread)),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // DASHBOARD
  // -------------------------------------------------------------------------

  Future<Map<String, Object?>> _loadDashboard() async {
    final db = ref.read(dbProvider);
    final uid = ref.read(sessionProvider).userId!;
    final profile = await db.getProviderProfile(uid);
    final bookings = await db.getBookings(providerUserId: uid);
    final earnings = await db.getProviderEarnings(uid);
    final reviews = await db.getReviews(providerUserId: uid);
    final availability = await db.getProviderAvailability(uid);
    return {
      'profile': profile,
      'bookings': bookings,
      'earnings': earnings,
      'reviews': reviews,
      'availability': availability,
    };
  }

  Widget _dashboardPage() {
    final session = ref.watch(sessionProvider);
    final uid = session.userId!;
    final db = ref.read(dbProvider);
    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: FutureBuilder<Map<String, Object?>>(
        future: _loadDashboard(),
        builder: (context, snap) {
          final data = snap.data ?? {};
          final profile =
              (data['profile'] as Map?)?.cast<String, Object?>() ?? {};
          final bookings =
              (data['bookings'] as List?)?.cast<Map<String, Object?>>() ??
                  const <Map<String, Object?>>[];
          final earnings =
              (data['earnings'] as List?)?.cast<Map<String, Object?>>() ??
                  const <Map<String, Object?>>[];
          final reviews =
              (data['reviews'] as List?)?.cast<Map<String, Object?>>() ??
                  const <Map<String, Object?>>[];
          final availability =
              (data['availability'] as List?)?.cast<Map<String, Object?>>() ??
                  const <Map<String, Object?>>[];
          final verification = '${profile['verification_status'] ?? 'PENDING'}';
          final online = profile['is_available'] == 1;
          final now = DateTime.now();
          double todaySum = 0;
          double monthSum = 0;
          double totalNet = 0;
          for (final e in earnings) {
            final d = DateTime.tryParse('${e['created_at']}');
            final amt = (e['net_amount'] as num?)?.toDouble() ?? 0;
            totalNet += amt;
            if (d != null &&
                d.year == now.year &&
                d.month == now.month &&
                d.day == now.day) {
              todaySum += amt;
            }
            if (d != null && d.year == now.year && d.month == now.month) {
              monthSum += amt;
            }
          }
          final pending =
              bookings.where((b) => '${b['status']}' == 'ASSIGNED').length;
          final active = bookings
              .where((b) => ['ACCEPTED', 'ARRIVED', 'IN_PROGRESS']
                  .contains('${b['status']}'))
              .length;
          final completed =
              bookings.where((b) => '${b['status']}' == 'COMPLETED').length;
          final activeJobs = bookings
              .where((b) => [
                    'ASSIGNED',
                    'ACCEPTED',
                    'ARRIVED',
                    'IN_PROGRESS',
                  ].contains('${b['status']}'))
              .toList();
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
            children: [
              PageHeader(
                title: 'Provider dashboard',
                subtitle:
                    'Welcome back, ${session.name.split(RegExp(r'\s+')).first}. Here is your work at a glance.',
                icon: Icons.engineering_rounded,
                actions: [
                  _notificationsButton(),
                  IconButton.filledTonal(
                    tooltip: 'Refresh',
                    onPressed: () => setState(() {}),
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (snap.connectionState == ConnectionState.waiting &&
                  data.isEmpty) ...[
                const SizedBox(height: 12),
                const SkeletonGrid(count: 4, minItemWidth: 150),
                const SizedBox(height: 12),
                const SkeletonList(count: 2, itemHeight: 120),
              ],
              if (verification != 'APPROVED') ...[
                InfoBanner(
                  icon: Icons.verified_user_outlined,
                  title: 'KYC verification: $verification',
                  message:
                      'Admin approval is required before jobs can be auto-assigned to you. Keep your skills, service areas and KYC documents up to date in Profile.',
                  color:
                      verification == 'REJECTED' || verification == 'SUSPENDED'
                          ? ServiaTheme.danger
                          : ServiaTheme.warning,
                  actionLabel: 'Open profile',
                  onAction: () => _goTo(3),
                ),
                const SizedBox(height: 12),
              ],
              SoftCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color:
                            (online ? ServiaTheme.success : ServiaTheme.muted)
                                .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        online
                            ? Icons.wifi_tethering_rounded
                            : Icons.wifi_tethering_off_rounded,
                        color: online ? ServiaTheme.success : ServiaTheme.muted,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            online ? 'You are online' : 'You are offline',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            online
                                ? 'Auto-assignment can send you new jobs.'
                                : 'Turn availability on to receive new jobs.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: online,
                      onChanged: (v) async {
                        await db.setProviderOnline(uid, v);
                        if (!context.mounted) return;
                        showServiaSnack(
                          context,
                          v
                              ? 'You are now available for jobs.'
                              : 'You are now offline.',
                        );
                        if (mounted) setState(() {});
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ResponsiveGrid(
                minItemWidth: 150,
                spacing: 10,
                runSpacing: 10,
                children: [
                  StatCard(
                    label: "Today's earnings",
                    value: fmtMoney(todaySum),
                    icon: Icons.today_rounded,
                    color: ServiaTheme.success,
                    caption: 'DEMO',
                  ),
                  StatCard(
                    label: 'This month',
                    value: fmtMoney(monthSum),
                    icon: Icons.calendar_month_rounded,
                    color: ServiaTheme.info,
                  ),
                  StatCard(
                    label: 'Total net earned',
                    value: fmtMoney(totalNet),
                    icon: Icons.savings_rounded,
                    color: ServiaTheme.orange,
                    caption: 'AFTER 15% FEE',
                  ),
                  StatCard(
                    label: 'New job requests',
                    value: '$pending',
                    icon: Icons.notifications_active_rounded,
                    color: ServiaTheme.warning,
                    caption: pending > 0 ? 'ACTION NEEDED' : null,
                  ),
                  StatCard(
                    label: 'Active jobs',
                    value: '$active',
                    icon: Icons.timelapse_rounded,
                    color: ServiaTheme.orangeSoft,
                  ),
                  StatCard(
                    label: 'Completed jobs',
                    value: '$completed',
                    icon: Icons.task_alt_rounded,
                    color: ServiaTheme.success,
                  ),
                  StatCard(
                    label: 'Rating',
                    value:
                        '${((profile['rating'] as num?)?.toDouble() ?? 0).toStringAsFixed(1)} ★',
                    icon: Icons.star_rounded,
                    color: Colors.amber.shade700,
                    caption: '${reviews.length} reviews',
                  ),
                  StatCard(
                    label: 'Experience',
                    value: '${profile['experience_years'] ?? 0} yrs',
                    icon: Icons.workspace_premium_rounded,
                    color: ServiaTheme.info,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (availability.isNotEmpty) ...[
                SectionHeader(
                  title: 'Availability this week',
                  icon: Icons.event_available_rounded,
                  actionLabel: 'Edit schedule',
                  onAction: () => _goTo(3),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: availability.take(7).map((a) {
                    final active = a['is_available'] == 1;
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? ServiaTheme.success.withValues(alpha: 0.1)
                            : Theme.of(context)
                                .colorScheme
                                .surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: active
                              ? ServiaTheme.success.withValues(alpha: 0.3)
                              : Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                      child: Text(
                        active
                            ? '${a['day_of_week']} ${a['start_time']}-${a['end_time']}'
                            : '${a['day_of_week']} Off',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: active
                              ? ServiaTheme.success
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 16),
              SectionHeader(
                title: 'Weekly net earnings (demo)',
                subtitle: 'Last 7 days from completed jobs',
                icon: Icons.bar_chart_rounded,
                actionLabel: 'All earnings',
                onAction: () => _goTo(2),
              ),
              const SizedBox(height: 8),
              SoftCard(
                padding: const EdgeInsets.all(14),
                child: _WeeklyEarningsBars(earnings: earnings),
              ),
              const SizedBox(height: 18),
              SectionHeader(
                title: 'Active jobs (${activeJobs.length})',
                icon: Icons.work_history_rounded,
                actionLabel: 'View all jobs',
                onAction: () => _goTo(1),
              ),
              const SizedBox(height: 8),
              if (activeJobs.isEmpty)
                EmptyState(
                  icon: Icons.work_off_outlined,
                  title: 'No active jobs right now',
                  subtitle:
                      'New jobs assigned by the admin or auto-assignment will appear here. Make sure you are online and KYC approved.',
                  actionLabel: 'Browse all jobs',
                  onAction: () => _goTo(1),
                )
              else
                ...activeJobs.take(4).map((b) => _jobCard(b)),
              if (reviews.isNotEmpty) ...[
                const SizedBox(height: 12),
                SectionHeader(
                  title: 'Recent customer reviews',
                  icon: Icons.rate_review_rounded,
                ),
                const SizedBox(height: 8),
                ...reviews.take(3).map(
                      (r) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: SoftCard(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${r['service_name'] ?? 'Service'} • ${r['customer_name'] ?? 'Customer'}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: List.generate(
                                      (r['rating'] as num?)?.toInt() ?? 0,
                                      (_) => const Icon(
                                        Icons.star_rounded,
                                        size: 15,
                                        color: Colors.amber,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if ('${r['comment'] ?? ''}'
                                  .trim()
                                  .isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  '${r['comment']}',
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ],
                              const SizedBox(height: 3),
                              Text(
                                fmtDate('${r['created_at']}'),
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
                    ),
              ],
            ],
          );
        },
      ),
    );
  }

  // -------------------------------------------------------------------------
  // JOBS
  // -------------------------------------------------------------------------

  Widget _jobsPage() {
    final uid = ref.watch(sessionProvider).userId!;
    final db = ref.read(dbProvider);
    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: FutureBuilder<List<Map<String, Object?>>>(
        future: db.getBookings(providerUserId: uid),
        builder: (context, snap) {
          final all = snap.data ?? const <Map<String, Object?>>[];
          final q = _jobQuery.trim().toLowerCase();
          final filtered = all.where((b) {
            final status = '${b['status']}';
            final matches = switch (_jobFilter) {
              'NEW' => status == 'ASSIGNED',
              'ACTIVE' =>
                ['ACCEPTED', 'ARRIVED', 'IN_PROGRESS'].contains(status),
              'COMPLETED' => status == 'COMPLETED',
              'CANCELLED' => ['CANCELLED', 'REJECTED'].contains(status),
              _ => true,
            };
            if (!matches) return false;
            if (q.isEmpty) return true;
            return '${b['service_name']} ${b['booking_number'] ?? ''} ${b['customer_name'] ?? ''} ${b['address_text'] ?? ''}'
                .toLowerCase()
                .contains(q);
          }).toList();
          int count(bool Function(String) test) =>
              all.where((b) => test('${b['status']}')).length;
          final newCount = count((s) => s == 'ASSIGNED');
          final activeCount = count(
            (s) => ['ACCEPTED', 'ARRIVED', 'IN_PROGRESS'].contains(s),
          );
          final completedCount = count((s) => s == 'COMPLETED');
          final cancelledCount =
              count((s) => ['CANCELLED', 'REJECTED'].contains(s));
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
            children: [
              PageHeader(
                title: 'Jobs',
                subtitle:
                    'Accept new requests, verify the customer OTP, chat and complete work.',
                icon: Icons.work_rounded,
                actions: [
                  _notificationsButton(),
                  IconButton.filledTonal(
                    tooltip: 'Refresh jobs',
                    onPressed: () => setState(() {}),
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Search by service, booking no, customer or area',
                ),
                onChanged: (v) => setState(() => _jobQuery = v),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoicePill(
                      label: 'All (${all.length})',
                      selected: _jobFilter == 'ALL',
                      onTap: () => setState(() => _jobFilter = 'ALL'),
                    ),
                    const SizedBox(width: 8),
                    ChoicePill(
                      label: 'New ($newCount)',
                      selected: _jobFilter == 'NEW',
                      onTap: () => setState(() => _jobFilter = 'NEW'),
                    ),
                    const SizedBox(width: 8),
                    ChoicePill(
                      label: 'Active ($activeCount)',
                      selected: _jobFilter == 'ACTIVE',
                      onTap: () => setState(() => _jobFilter = 'ACTIVE'),
                    ),
                    const SizedBox(width: 8),
                    ChoicePill(
                      label: 'Completed ($completedCount)',
                      selected: _jobFilter == 'COMPLETED',
                      onTap: () => setState(() => _jobFilter = 'COMPLETED'),
                    ),
                    const SizedBox(width: 8),
                    ChoicePill(
                      label: 'Cancelled ($cancelledCount)',
                      selected: _jobFilter == 'CANCELLED',
                      onTap: () => setState(() => _jobFilter = 'CANCELLED'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (snap.connectionState == ConnectionState.waiting)
                const Padding(
                  padding: EdgeInsets.all(30),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (all.isEmpty)
                const EmptyState(
                  icon: Icons.work_off_outlined,
                  title: 'No jobs assigned yet',
                  subtitle:
                      'Jobs appear here when the admin assigns them or auto-assignment matches your skills, service areas and availability. Keep your profile and KYC up to date and stay online.',
                )
              else if (filtered.isEmpty)
                const EmptyState(
                  icon: Icons.filter_alt_off_rounded,
                  title: 'No matching jobs',
                  subtitle: 'Try a different filter or search term.',
                )
              else
                ...filtered.map(_jobCard),
            ],
          );
        },
      ),
    );
  }

  Widget _jobCard(Map<String, Object?> b) {
    final status = '${b['status']}';
    final scheme = Theme.of(context).colorScheme;
    final active =
        ['ASSIGNED', 'ACCEPTED', 'ARRIVED', 'IN_PROGRESS'].contains(status);
    final hasCustomer = (b['customer_user_id'] as num?) != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: ServiaTheme.orangeSoftTint,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    categoryIconFor('${b['category_name'] ?? ''}'),
                    color: ServiaTheme.teal,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${b['service_name']}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15.5,
                        ),
                      ),
                      Text(
                        'Booking #${b['booking_number'] ?? shortId('${b['id']}')} • ${b['category_name'] ?? ''}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(status),
              ],
            ),
            const SizedBox(height: 8),
            DetailRow(
              label: 'Schedule',
              value:
                  '${fmtDateShort('${b['scheduled_date']}')} • ${b['scheduled_slot']}',
              icon: Icons.schedule_outlined,
            ),
            DetailRow(
              label: 'Customer',
              value: '${b['customer_name']} • ${b['customer_phone']}',
              icon: Icons.person_outline_rounded,
            ),
            DetailRow(
              label: 'Address',
              value: '${b['address_text']}',
              icon: Icons.location_on_outlined,
            ),
            if ('${b['instructions'] ?? ''}'.trim().isNotEmpty)
              DetailRow(
                label: 'Notes',
                value: '${b['instructions']}',
                icon: Icons.notes_outlined,
              ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Payout ${fmtMoney(((b['total_amount'] as num?)?.toDouble() ?? 0) * 0.85)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: ServiaTheme.success,
                    fontSize: 14,
                  ),
                ),
                Text(
                  'Total ${fmtMoney((b['total_amount'] as num?)?.toDouble() ?? 0)} • 15% fee (demo)',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                StatusBadge(
                  '${b['payment_status'] ?? 'PENDING'}',
                  label:
                      '${b['payment_status'] ?? 'PENDING'} • ${b['payment_method'] ?? '-'}',
                ),
              ],
            ),
            if ('${b['reject_reason'] ?? ''}'.isNotEmpty &&
                status == 'CANCELLED')
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Reason: ${b['reject_reason']}',
                  style:
                      TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                ),
              ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (status == 'ASSIGNED') ...[
                  ElevatedButton.icon(
                    onPressed: () => _setStatus(b, 'ACCEPTED',
                        note: 'Job accepted by provider'),
                    icon: const Icon(Icons.check_rounded, size: 17),
                    label: const Text('Accept job'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _declineJob(b),
                    icon: const Icon(Icons.close_rounded, size: 17),
                    label: const Text('Decline'),
                  ),
                ],
                if (status == 'ACCEPTED')
                  ElevatedButton.icon(
                    onPressed: () =>
                        _setStatus(b, 'ARRIVED', note: 'Provider arrived'),
                    icon: const Icon(Icons.location_on_rounded, size: 17),
                    label: const Text('Mark arrived'),
                  ),
                if (status == 'ARRIVED')
                  ElevatedButton.icon(
                    onPressed: () => _startWithOtp(b),
                    icon: const Icon(Icons.lock_open_rounded, size: 17),
                    label: const Text('Verify OTP & start'),
                  ),
                if (status == 'IN_PROGRESS')
                  ElevatedButton.icon(
                    onPressed: () => _completeJob(b),
                    icon: const Icon(Icons.task_alt_rounded, size: 17),
                    label: const Text('Complete job'),
                  ),
                if (active) ...[
                  OutlinedButton.icon(
                    onPressed: () => showBookingQuotesSheet(
                      context,
                      ref,
                      booking: b,
                      asProvider: true,
                      onChanged: () => setState(() {}),
                    ),
                    icon: const Icon(Icons.request_quote_outlined, size: 16),
                    label: const Text('Quote'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => showChatSheet(
                      context,
                      booking: b,
                      asCustomer: false,
                    ),
                    icon:
                        const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                    label: const Text('Chat'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _addPhotoNote(b),
                    icon: const Icon(Icons.add_a_photo_outlined, size: 16),
                    label: const Text('Photo note'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _cancelJob(b),
                    icon: const Icon(Icons.cancel_outlined, size: 16),
                    label: const Text('Cancel'),
                  ),
                ],
                OutlinedButton.icon(
                  onPressed: () => showTimelineSheet(context, b, showOtp: true),
                  icon: const Icon(Icons.timeline_rounded, size: 16),
                  label: const Text('Details'),
                ),
                if (hasCustomer && !active && status == 'COMPLETED')
                  OutlinedButton.icon(
                    onPressed: () => showChatSheet(
                      context,
                      booking: b,
                      asCustomer: false,
                    ),
                    icon:
                        const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                    label: const Text('Chat'),
                  ),
                if (status == 'COMPLETED')
                  OutlinedButton.icon(
                    onPressed: () => _downloadInvoice(b),
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                    label: const Text('Invoice PDF'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _setStatus(
    Map<String, Object?> b,
    String status, {
    String? note,
  }) async {
    final err = await ref.read(dbProvider).updateBookingStatusV2(
          bookingId: '${b['id']}',
          status: status,
          note: note,
          actorRole: 'provider',
          actorUserId: ref.read(sessionProvider).userId,
        );
    if (!mounted) return;
    showServiaSnack(
      context,
      err ??
          (status == 'COMPLETED'
              ? 'Job completed. Your earnings and customer loyalty points were updated (demo).'
              : 'Status updated to ${statusLabel(status)}.'),
      error: err != null,
    );
    ref.invalidate(myBookingsProvider);
    ref.invalidate(notificationsProvider);
    setState(() {});
  }

  Future<void> _declineJob(Map<String, Object?> b) async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Decline this job?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'The booking returns to the pool and is offered to another available provider (or the admin reassigns it).',
              style: TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: reason,
              decoration: const InputDecoration(labelText: 'Reason'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep job'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Decline job'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final text = reason.text.trim();
    if (text.length < 3) {
      if (mounted) {
        showServiaSnack(context, 'Please add a short reason for declining.',
            error: true);
      }
      return;
    }
    final err = await ref.read(dbProvider).rejectJobByProvider(
          bookingId: '${b['id']}',
          providerUserId: ref.read(sessionProvider).userId!,
          reason: text,
        );
    if (!mounted) return;
    showServiaSnack(
      context,
      err ?? 'Job declined and returned for reassignment.',
      error: err != null,
    );
    ref.invalidate(myBookingsProvider);
    setState(() {});
  }

  Future<void> _cancelJob(Map<String, Object?> b) async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel this job?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Cancelling an accepted job is recorded in the booking timeline and notifies the customer and admin.',
              style: TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: reason,
              decoration: const InputDecoration(labelText: 'Reason'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep job'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel job'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final err = await ref.read(dbProvider).cancelBooking(
          '${b['id']}',
          reason: reason.text.trim().isEmpty
              ? 'Cancelled by provider'
              : reason.text.trim(),
          actorRole: 'provider',
          actorUserId: ref.read(sessionProvider).userId,
        );
    if (!mounted) return;
    showServiaSnack(context, err ?? 'Job cancelled.', error: err != null);
    ref.invalidate(myBookingsProvider);
    setState(() {});
  }

  Future<void> _startWithOtp(Map<String, Object?> b) async {
    final otp = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enter customer OTP'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ask the customer for the start OTP shown in their booking details.\nDemo hint: ${b['otp_code'] ?? '----'}',
              style: const TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: otp,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(labelText: 'OTP'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Back'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Verify & start'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final db = ref.read(dbProvider);
    final valid = await db.verifyBookingOtp('${b['id']}', otp.text);
    if (!valid) {
      if (mounted) {
        showServiaSnack(context, 'Invalid OTP. Please try again.', error: true);
      }
      return;
    }
    await _setStatus(b, 'IN_PROGRESS', note: 'OTP verified, work started');
  }

  Future<void> _completeJob(Map<String, Object?> b) async {
    final notes = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Complete job'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Work notes are saved to the booking timeline. 15% platform fee (demo) applies to your payout.',
              style: TextStyle(
                fontSize: 12.5,
                color: Theme.of(ctx).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: notes,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Work notes (optional)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Back'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Mark completed'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _setStatus(
      b,
      'COMPLETED',
      note: notes.text.trim().isEmpty ? 'Job completed' : notes.text.trim(),
    );
  }

  Future<void> _addPhotoNote(Map<String, Object?> b) async {
    String phase = 'BEFORE';
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Add job photo note (demo)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Offline demo: attach a text note or a local file path/URL reference. Real image uploads are not connected.',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final p in const ['BEFORE', 'AFTER', 'ISSUE'])
                      ChoicePill(
                        label: p,
                        selected: phase == p,
                        onTap: () => setD(() => phase = p),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: note,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Photo note / local path',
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
              child: const Text('Save note'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final text = note.text.trim();
    if (text.length < 3) {
      if (mounted) {
        showServiaSnack(context, 'Please write a short photo note.',
            error: true);
      }
      return;
    }
    await ref.read(dbProvider).addBookingPhoto(
          bookingId: '${b['id']}',
          phase: phase,
          localPath: text,
        );
    if (mounted) {
      showServiaSnack(context, 'Photo note saved to the booking timeline.');
    }
  }

  Future<void> _downloadInvoice(Map<String, Object?> b) async {
    try {
      final doc = await PdfService.bookingInvoice(b);
      await PdfService.sharePdf(
        'servia-invoice-${b['booking_number'] ?? shortId('${b['id']}')}.pdf',
        doc,
      );
    } catch (e) {
      if (mounted) {
        showServiaSnack(context, 'Could not create invoice PDF: $e',
            error: true);
      }
    }
  }

  // -------------------------------------------------------------------------
  // EARNINGS
  // -------------------------------------------------------------------------

  Widget _earningsPage() {
    final session = ref.watch(sessionProvider);
    final uid = session.userId!;
    final db = ref.read(dbProvider);
    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: FutureBuilder<List<Map<String, Object?>>>(
        future: db.getProviderEarnings(uid),
        builder: (context, snap) {
          final list = snap.data ?? const <Map<String, Object?>>[];
          final total = list.fold<double>(
            0,
            (p, e) => p + ((e['net_amount'] as num?)?.toDouble() ?? 0),
          );
          final gross = list.fold<double>(
            0,
            (p, e) => p + ((e['amount'] as num?)?.toDouble() ?? 0),
          );
          final commission = list.fold<double>(
            0,
            (p, e) => p + ((e['commission_amount'] as num?)?.toDouble() ?? 0),
          );
          final now = DateTime.now();
          final thisMonth = list.where((e) {
            final d = DateTime.tryParse('${e['created_at']}');
            return d != null && d.year == now.year && d.month == now.month;
          }).fold<double>(
            0,
            (p, e) => p + ((e['net_amount'] as num?)?.toDouble() ?? 0),
          );
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
            children: [
              const PageHeader(
                title: 'Earnings',
                subtitle:
                    'Demo earnings from completed jobs — stored locally, no real payouts.',
                icon: Icons.currency_rupee_rounded,
              ),
              const SizedBox(height: 14),
              GradientHero(
                eyebrow: 'Net earnings • demo',
                title: fmtMoney(total),
                subtitle:
                    'Gross ${fmtMoney(gross)} minus 15% platform commission ${fmtMoney(commission)}. All figures are simulated.',
                icon: Icons.savings_rounded,
                colors: const [
                  Color(0xFF14532D),
                  Color(0xFF16A34A),
                  Color(0xFF4ADE80),
                ],
                actions: [
                  HeroButton(
                    label: 'Download report (PDF)',
                    icon: Icons.picture_as_pdf_rounded,
                    onPressed: list.isEmpty
                        ? () => showServiaSnack(
                              context,
                              'Complete a job first to generate an earnings report.',
                              error: true,
                            )
                        : () => _downloadEarningsPdf(list),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ResponsiveGrid(
                minItemWidth: 150,
                spacing: 10,
                runSpacing: 10,
                children: [
                  StatCard(
                    label: 'Gross billed',
                    value: fmtMoney(gross),
                    icon: Icons.receipt_long_rounded,
                    color: ServiaTheme.info,
                  ),
                  StatCard(
                    label: 'Platform commission',
                    value: fmtMoney(commission),
                    icon: Icons.percent_rounded,
                    color: ServiaTheme.warning,
                    caption: '15% DEMO',
                  ),
                  StatCard(
                    label: 'Net earned',
                    value: fmtMoney(total),
                    icon: Icons.account_balance_wallet_rounded,
                    color: ServiaTheme.success,
                  ),
                  StatCard(
                    label: 'This month',
                    value: fmtMoney(thisMonth),
                    icon: Icons.calendar_month_rounded,
                    color: ServiaTheme.orange,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const SectionHeader(
                title: 'Last 7 days',
                subtitle: 'Net earnings by day',
                icon: Icons.bar_chart_rounded,
              ),
              const SizedBox(height: 8),
              SoftCard(
                padding: const EdgeInsets.all(14),
                child: _WeeklyEarningsBars(earnings: list),
              ),
              const SizedBox(height: 18),
              SectionHeader(
                title: 'Earnings history (${list.length})',
                icon: Icons.history_rounded,
              ),
              const SizedBox(height: 8),
              if (snap.connectionState == ConnectionState.waiting)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (list.isEmpty)
                const EmptyState(
                  icon: Icons.savings_outlined,
                  title: 'No earnings yet',
                  subtitle:
                      'Complete an assigned job in the Jobs tab and your net payout will be recorded here.',
                )
              else
                ...list.map(
                  (e) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SoftCard(
                      padding: const EdgeInsets.all(13),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color:
                                  ServiaTheme.success.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.arrow_downward_rounded,
                              color: ServiaTheme.success,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Net ${fmtMoney((e['net_amount'] as num?)?.toDouble() ?? 0)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 14.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Booking ${shortId('${e['booking_id']}')} • Gross ${fmtMoney((e['amount'] as num?)?.toDouble() ?? 0)} • Fee ${fmtMoney((e['commission_amount'] as num?)?.toDouble() ?? 0)}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  fmtDate('${e['created_at']}'),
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
                          const StatusBadge(
                            'SUCCESS',
                            label: 'EARNED',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              _ProviderPayoutSection(
                uid: uid,
                providerName: session.name,
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _downloadEarningsPdf(List<Map<String, Object?>> list) async {
    try {
      final doc = await PdfService.simpleReport(
        'Servia Provider Earnings (DEMO)',
        ['Date', 'Booking', 'Gross', 'Commission', 'Net'],
        list.map((e) {
          final created = '${e['created_at'] ?? ''}';
          return [
            fmtDateShort(created),
            shortId('${e['booking_id'] ?? ''}'),
            '${(e['amount'] as num?)?.toDouble() ?? 0}',
            '${(e['commission_amount'] as num?)?.toDouble() ?? 0}',
            '${(e['net_amount'] as num?)?.toDouble() ?? 0}',
          ];
        }).toList(),
        note:
            'DEMO report generated locally from SQLite. Amounts are simulated in INR; no real payouts were made.',
      );
      await PdfService.sharePdf('servia-provider-earnings.pdf', doc);
    } catch (e) {
      if (mounted) {
        showServiaSnack(context, 'Could not create earnings PDF: $e',
            error: true);
      }
    }
  }

  // -------------------------------------------------------------------------
  // PROFILE
  // -------------------------------------------------------------------------

  Future<Map<String, Object?>> _loadProfile() async {
    final db = ref.read(dbProvider);
    final uid = ref.read(sessionProvider).userId!;
    final profile = await db.getProviderProfile(uid);
    final skills = await db.getProviderSkills(uid);
    final areas = await db.getProviderAreas(uid);
    final avail = await db.getProviderAvailability(uid);
    final docs = await db.getProviderDocuments(uid);
    final bookings = await db.getBookings(providerUserId: uid);
    return {
      'profile': profile,
      'skills': skills,
      'areas': areas,
      'avail': avail,
      'docs': docs,
      'completed':
          bookings.where((b) => '${b['status']}' == 'COMPLETED').length,
    };
  }

  Widget _profilePage() {
    final session = ref.watch(sessionProvider);
    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: FutureBuilder<Map<String, Object?>>(
        future: _loadProfile(),
        builder: (context, snap) {
          final d = snap.data ?? {};
          final p = (d['profile'] as Map?)?.cast<String, Object?>() ?? {};
          final skills = (d['skills'] as List?)?.cast<Map<String, Object?>>() ??
              const <Map<String, Object?>>[];
          final areas = (d['areas'] as List?)?.cast<Map<String, Object?>>() ??
              const <Map<String, Object?>>[];
          final avail = (d['avail'] as List?)?.cast<Map<String, Object?>>() ??
              const <Map<String, Object?>>[];
          final docs = (d['docs'] as List?)?.cast<Map<String, Object?>>() ??
              const <Map<String, Object?>>[];
          final verification = '${p['verification_status'] ?? 'PENDING'}';
          final rating = (p['rating'] as num?)?.toDouble() ?? 0;
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
            children: [
              const PageHeader(
                title: 'Profile & settings',
                subtitle:
                    'Account, business details, skills, availability and KYC.',
                icon: Icons.person_rounded,
              ),
              const SizedBox(height: 14),
              SoftCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AvatarInitials(name: session.name, size: 56),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            session.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 18,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${session.username} • ${session.phone}',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                          if (session.email.isNotEmpty)
                            Text(
                              session.email,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              const StatusBadge('PROVIDER', label: 'PROVIDER'),
                              StatusBadge(
                                verification,
                                label: 'KYC $verification',
                              ),
                              StatusBadge(
                                p['is_available'] == 1 ? 'ACTIVE' : 'INACTIVE',
                                label: p['is_available'] == 1
                                    ? 'ONLINE'
                                    : 'OFFLINE',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ResponsiveGrid(
                minItemWidth: 140,
                spacing: 10,
                runSpacing: 10,
                children: [
                  MiniSummary(
                    label: 'Rating',
                    value: '${rating.toStringAsFixed(1)} ★',
                    color: ServiaTheme.warning,
                  ),
                  MiniSummary(
                    label: 'Completed jobs',
                    value: '${d['completed'] ?? 0}',
                    color: ServiaTheme.success,
                  ),
                  MiniSummary(
                    label: 'Experience',
                    value: '${p['experience_years'] ?? 0} yrs',
                    color: ServiaTheme.info,
                  ),
                  MiniSummary(
                    label: 'Skills',
                    value: '${skills.length}',
                    color: ServiaTheme.orange,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (verification != 'APPROVED')
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: InfoBanner(
                    icon: Icons.verified_user_outlined,
                    title: 'Verification is $verification',
                    message:
                        'An administrator reviews your profile and KYC documents. You can accept jobs once approved.',
                    color: verification == 'REJECTED' ||
                            verification == 'SUSPENDED'
                        ? ServiaTheme.danger
                        : ServiaTheme.warning,
                  ),
                ),
              const SectionHeader(
                title: 'Account',
                icon: Icons.badge_rounded,
              ),
              const SizedBox(height: 8),
              _profileAction(
                Icons.edit_rounded,
                'Edit account details',
                'Name, email and phone number',
                () async {
                  await showEditAccountDialog(context, ref);
                  setState(() {});
                },
              ),
              _profileAction(
                Icons.lock_outline_rounded,
                'Change password',
                'Update your local login password',
                () => showChangePasswordDialog(context, ref),
              ),
              _profileAction(
                Icons.notifications_outlined,
                'Notifications',
                'Job assignments, chats, support and payment alerts',
                () => showNotificationsSheet(context, ref),
              ),
              _profileAction(
                Icons.notifications_active_outlined,
                'Notification preferences',
                'Choose which alerts appear in your inbox',
                () => showNotificationPreferencesSheet(context, ref),
              ),
              _profileAction(
                Icons.support_agent_rounded,
                'Help & support tickets',
                'Raise an issue and chat with the Servia team',
                () => showSupportSheet(
                  context,
                  role: 'provider',
                  userId: session.userId,
                ),
              ),
              _profileAction(
                Icons.gavel_rounded,
                'Disputes',
                'Customer disputes on your jobs and support replies',
                () => showDisputeListSheet(context, ref, role: 'provider'),
              ),
              const SizedBox(height: 12),
              const SectionHeader(
                title: 'Business profile',
                icon: Icons.storefront_rounded,
              ),
              const SizedBox(height: 8),
              _profileAction(
                Icons.work_outline_rounded,
                'Service area, experience & bio',
                '${p['service_area'] ?? 'Not set'} • ${p['experience_years'] ?? 0} yrs experience',
                () async {
                  await _editProviderProfile(p);
                  setState(() {});
                },
              ),
              _profileAction(
                Icons.handyman_outlined,
                'Skills (${skills.length})',
                skills.isEmpty
                    ? 'Add the services you can handle'
                    : skills.map((s) => '${s['service_name']}').join(', '),
                () => _manageSkills(skills),
              ),
              _profileAction(
                Icons.location_city_rounded,
                'Service areas (${areas.length})',
                areas.isEmpty
                    ? 'Add the areas you cover'
                    : areas.map((a) => '${a['area_name']}').join(', '),
                () => _manageAreas(areas),
              ),
              _profileAction(
                Icons.event_available_rounded,
                'Weekly availability (${avail.length})',
                avail.isEmpty
                    ? 'Set the days and hours you can work'
                    : '${avail.length} availability slot(s) saved',
                () => _manageAvailability(avail),
              ),
              _profileAction(
                Icons.verified_user_outlined,
                'KYC documents (${docs.length})',
                'Upload local references for admin review (demo)',
                () => _manageDocs(docs),
              ),
              const SizedBox(height: 12),
              _profileAction(
                Icons.info_outline_rounded,
                'About & app limits',
                'Local demo capabilities and limitations',
                () => showAboutDialog(
                  context: context,
                  applicationName: 'Servia Provider',
                  applicationVersion: '1.1.0',
                  applicationIcon: const Icon(Icons.engineering_rounded,
                      color: ServiaTheme.orange, size: 36),
                  children: const [
                    SizedBox(height: 8),
                    Text(
                      'Provider workspace for the offline-first Servia demo.\n\nLimits:\n• Earnings, payouts and commissions are simulated. No real money is transferred.\n• Job photo entries are text notes/path references only; no image upload service is connected.\n• KYC documents are stored as local text notes in SQLite on this device.\n• Chat and notifications are local-only and do not sync across devices.',
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _profileAction(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SoftCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        onTap: onTap,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: ServiaTheme.orangeSoftTint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: ServiaTheme.teal, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 20),
          ],
        ),
      ),
    );
  }

  Future<void> _editProviderProfile(Map<String, Object?> p) async {
    final area = TextEditingController(text: '${p['service_area'] ?? ''}');
    final bio = TextEditingController(text: '${p['bio'] ?? ''}');
    final exp = TextEditingController(text: '${p['experience_years'] ?? 0}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit provider profile'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: area,
                decoration: const InputDecoration(
                  labelText: 'Service area / city',
                  prefixIcon: Icon(Icons.location_city_outlined),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: exp,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Experience (years)',
                  prefixIcon: Icon(Icons.workspace_premium_outlined),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: bio,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Short bio',
                  prefixIcon: Icon(Icons.notes_outlined),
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
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (area.text.trim().isEmpty) {
      if (mounted) {
        showServiaSnack(context, 'Service area is required.', error: true);
      }
      return;
    }
    await ref.read(dbProvider).updateProviderProfile(
      ref.read(sessionProvider).userId!,
      {
        'service_area': area.text.trim(),
        'bio': bio.text.trim(),
        'experience_years': int.tryParse(exp.text.trim()) ?? 0,
      },
    );
    if (mounted) showServiaSnack(context, 'Provider profile updated.');
  }

  void _manageSkills(List<Map<String, Object?>> skills) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.68,
          child: _SkillsSheet(skills: skills),
        ),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  void _manageAreas(List<Map<String, Object?>> areas) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.6,
          child: _AreasSheet(areas: areas),
        ),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  void _manageAvailability(List<Map<String, Object?>> avail) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.72,
          child: _AvailabilitySheet(avail: avail),
        ),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  void _manageDocs(List<Map<String, Object?>> docs) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.72,
          child: _DocsSheet(docs: docs),
        ),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }
}

// ---------------------------------------------------------------------------
// Weekly earnings bars (pure Flutter, no chart dependency)
// ---------------------------------------------------------------------------
