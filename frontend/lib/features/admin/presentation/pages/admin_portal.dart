import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
part 'admin_widgets_part.dart';
part 'admin_growth_part.dart';

const _adminDestinations = [
  PortalDestination('Dashboard', Icons.dashboard_rounded),
  PortalDestination('Bookings', Icons.receipt_long_rounded),
  PortalDestination('Services', Icons.design_services_rounded),
  PortalDestination('Providers', Icons.engineering_rounded),
  PortalDestination('Users', Icons.people_alt_rounded),
  PortalDestination('Coupons', Icons.local_offer_rounded),
  PortalDestination('Refunds', Icons.currency_exchange_rounded),
  PortalDestination('Support', Icons.support_agent_rounded),
  PortalDestination('Safety & logs', Icons.security_rounded),
  PortalDestination('Settings', Icons.settings_rounded),
  PortalDestination('Payouts', Icons.account_balance_wallet_rounded),
  PortalDestination('Disputes', Icons.gavel_rounded),
  PortalDestination('Demo studio', Icons.science_rounded),
  PortalDestination('Ops & exports', Icons.insights_rounded),
];

class AdminPortal extends ConsumerStatefulWidget {
  const AdminPortal({super.key});

  @override
  ConsumerState<AdminPortal> createState() => _AdminPortalState();
}

class _AdminPortalState extends ConsumerState<AdminPortal> {
  int _index = 0;
  String _bookingFilter = 'ALL';
  String _bookingQuery = '';
  String _serviceCategory = 'All Services';
  String _serviceQuery = '';
  String _providerFilter = 'ALL';
  String _userRoleFilter = 'ALL';
  String _userQuery = '';
  String _refundFilter = 'ALL';
  String _logsTab = 'SOS';

  void _goTo(int index) => setState(() => _index = index);

  /// Asks the administrator to confirm a destructive action before it runs.
  Future<bool> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: ServiaTheme.danger,
              foregroundColor: Colors.white,
            ),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _refreshAll() async {
    ref.invalidate(adminStatsProvider);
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
        page = _bookingsPage();
        break;
      case 2:
        page = _servicesPage();
        break;
      case 3:
        page = _providersPage();
        break;
      case 4:
        page = _usersPage();
        break;
      case 5:
        page = _couponsPage();
        break;
      case 6:
        page = _refundsPage();
        break;
      case 7:
        page = _supportPage();
        break;
      case 8:
        page = _safetyLogsPage();
        break;
      case 9:
        page = const _AdminSettingsTab();
        break;
      case 10:
        page = const _AdminPayoutsTab();
        break;
      case 11:
        page = const _AdminDisputesTab();
        break;
      case 12:
        page = const _AdminDemoStudioTab();
        break;
      default:
        page = const _AdminOpsTab();
    }
    return PortalScaffold(
      roleLabel: 'Admin',
      userName: session.name,
      destinations: _adminDestinations,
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

  Widget _roleBadge(String role) {
    final color = switch (role) {
      'admin' => ServiaTheme.danger,
      'provider' => ServiaTheme.info,
      _ => ServiaTheme.success,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(
        role.toUpperCase(),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 11,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // DASHBOARD
  // -------------------------------------------------------------------------

  Future<Map<String, Object?>> _loadDashboard() async {
    final db = ref.read(dbProvider);
    final stats = await db.getAdminStats();
    final top = await db.getTopServices();
    final byStatus = await db.getBookingStatusCounts();
    final revenue = await db.getRevenueByDay();
    final pendingRefunds = await db.getRefunds(status: 'PENDING');
    final sos = await db.getSosReports();
    final providers = await db.getAllProvidersWithProfile();
    final recentLogs = await db.getAuditLogs(limit: 6);
    return {
      'stats': stats,
      'top': top,
      'status': byStatus,
      'revenue': revenue,
      'pendingRefunds': pendingRefunds.length,
      'openSos': sos.where((s) => '${s['status']}' == 'OPEN').length,
      'pendingProviders': providers
          .where((p) => '${p['verification_status'] ?? 'PENDING'}' == 'PENDING')
          .toList(),
      'recentLogs': recentLogs,
    };
  }

  Widget _dashboardPage() {
    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: FutureBuilder<Map<String, Object?>>(
        future: _loadDashboard(),
        builder: (context, snap) {
          final data = snap.data ?? {};
          final stats = (data['stats'] as Map?)?.cast<String, Object?>() ?? {};
          final top = (data['top'] as List?)?.cast<Map<String, Object?>>() ??
              const <Map<String, Object?>>[];
          final byStatus =
              (data['status'] as List?)?.cast<Map<String, Object?>>() ??
                  const <Map<String, Object?>>[];
          final revenue =
              (data['revenue'] as List?)?.cast<Map<String, Object?>>() ??
                  const <Map<String, Object?>>[];
          final pendingKyc = (stats['pendingKyc'] as num?)?.toInt() ?? 0;
          final openTickets = (stats['openTickets'] as num?)?.toInt() ?? 0;
          final pendingRefunds = (data['pendingRefunds'] as num?)?.toInt() ?? 0;
          final openSos = (data['openSos'] as num?)?.toInt() ?? 0;
          final pendingProviders = (data['pendingProviders'] as List?)
                  ?.cast<Map<String, Object?>>() ??
              const <Map<String, Object?>>[];
          final recentLogs =
              (data['recentLogs'] as List?)?.cast<Map<String, Object?>>() ??
                  const <Map<String, Object?>>[];
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
            children: [
              PageHeader(
                title: 'Admin dashboard',
                subtitle:
                    'Live operational data from the local SQLite database.',
                icon: Icons.admin_panel_settings_rounded,
                actions: [
                  _notificationsButton(),
                  IconButton.filledTonal(
                    tooltip: 'Refresh dashboard',
                    onPressed: () => setState(() {}),
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              GradientHero(
                eyebrow: 'Servia operations • demo build',
                title: fmtMoney(
                  (stats['demoRevenue'] as num?)?.toDouble() ?? 0,
                ),
                subtitle:
                    'Total simulated revenue from successfully paid demo bookings. Wallet top-ups are excluded. No real payments are processed.',
                icon: Icons.insights_rounded,
                colors: const [
                  Color(0xFF0F172A),
                  Color(0xFF334155),
                  Color(0xFF64748B),
                ],
                actions: [
                  HeroButton(
                    label: 'Export summary PDF',
                    icon: Icons.picture_as_pdf_rounded,
                    onPressed: () => _exportSummaryPdf(stats, top),
                  ),
                  HeroButton(
                    label: 'Refresh data',
                    icon: Icons.refresh_rounded,
                    onPressed: () => setState(() {}),
                  ),
                ],
              ),
              if (snap.connectionState == ConnectionState.waiting &&
                  data.isEmpty) ...[
                const SizedBox(height: 14),
                const SkeletonGrid(count: 6, minItemWidth: 158),
                const SizedBox(height: 14),
                const SkeletonList(count: 2, itemHeight: 120),
              ],
              if (pendingKyc > 0 ||
                  openTickets > 0 ||
                  pendingRefunds > 0 ||
                  openSos > 0) ...[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    if (pendingKyc > 0)
                      _attentionTile(
                        icon: Icons.verified_user_outlined,
                        label: '$pendingKyc provider KYC pending review',
                        color: ServiaTheme.warning,
                        onTap: () => _goTo(3),
                      ),
                    if (openTickets > 0)
                      _attentionTile(
                        icon: Icons.support_agent_rounded,
                        label: '$openTickets open support ticket(s)',
                        color: ServiaTheme.info,
                        onTap: () => _goTo(7),
                      ),
                    if (pendingRefunds > 0)
                      _attentionTile(
                        icon: Icons.currency_exchange_rounded,
                        label: '$pendingRefunds refund request(s) pending',
                        color: ServiaTheme.orange,
                        onTap: () => _goTo(6),
                      ),
                    if (openSos > 0)
                      _attentionTile(
                        icon: Icons.sos_rounded,
                        label: '$openSos open SOS report(s)',
                        color: ServiaTheme.danger,
                        onTap: () => _goTo(8),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              ResponsiveGrid(
                minItemWidth: 158,
                spacing: 10,
                runSpacing: 10,
                children: [
                  StatCard(
                    label: 'Customers',
                    value: '${stats['totalCustomers'] ?? 0}',
                    icon: Icons.people_alt_rounded,
                    color: ServiaTheme.success,
                  ),
                  StatCard(
                    label: 'Providers',
                    value: '${stats['totalProviders'] ?? 0}',
                    icon: Icons.engineering_rounded,
                    color: ServiaTheme.info,
                  ),
                  StatCard(
                    label: 'Pending KYC',
                    value: '$pendingKyc',
                    icon: Icons.verified_user_outlined,
                    color: ServiaTheme.warning,
                    caption: pendingKyc > 0 ? 'REVIEW' : null,
                  ),
                  StatCard(
                    label: 'Total bookings',
                    value: '${stats['totalBookings'] ?? 0}',
                    icon: Icons.receipt_long_rounded,
                    color: ServiaTheme.orange,
                  ),
                  StatCard(
                    label: 'Active bookings',
                    value: '${stats['activeBookings'] ?? 0}',
                    icon: Icons.timelapse_rounded,
                    color: ServiaTheme.orangeSoft,
                  ),
                  StatCard(
                    label: 'Completed',
                    value: '${stats['completedBookings'] ?? 0}',
                    icon: Icons.task_alt_rounded,
                    color: ServiaTheme.success,
                  ),
                  StatCard(
                    label: 'Cancelled',
                    value: '${stats['cancelledBookings'] ?? 0}',
                    icon: Icons.cancel_outlined,
                    color: ServiaTheme.danger,
                  ),
                  StatCard(
                    label: 'Demo revenue',
                    value: fmtMoney(
                      (stats['demoRevenue'] as num?)?.toDouble() ?? 0,
                    ),
                    icon: Icons.currency_rupee_rounded,
                    color: ServiaTheme.success,
                    caption: 'SIMULATED',
                  ),
                  StatCard(
                    label: 'Approved refunds',
                    value: fmtMoney(
                      (stats['refundAmount'] as num?)?.toDouble() ?? 0,
                    ),
                    icon: Icons.undo_rounded,
                    color: ServiaTheme.danger,
                    caption: 'DEMO',
                  ),
                  StatCard(
                    label: 'Open tickets',
                    value: '$openTickets',
                    icon: Icons.support_agent_rounded,
                    color: ServiaTheme.info,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SectionHeader(
                title: 'Revenue — last 7 days (demo)',
                subtitle: 'Successful demo booking payments by day',
                icon: Icons.bar_chart_rounded,
              ),
              const SizedBox(height: 8),
              SoftCard(
                padding: const EdgeInsets.all(14),
                child: _AdminRevenueBars(revenue: revenue),
              ),
              const SizedBox(height: 18),
              const SectionHeader(
                title: 'Bookings by status',
                icon: Icons.donut_large_rounded,
              ),
              const SizedBox(height: 8),
              if (byStatus.isEmpty)
                const EmptyState(
                  icon: Icons.receipt_long_rounded,
                  title: 'No bookings yet',
                  subtitle:
                      'Bookings created by customers will be grouped by status here.',
                )
              else
                ResponsiveGrid(
                  minItemWidth: 170,
                  spacing: 10,
                  runSpacing: 10,
                  children: byStatus
                      .map(
                        (r) => SoftCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          child: Row(
                            children: [
                              StatusBadge('${r['status']}'),
                              const Spacer(),
                              Text(
                                '${r['count']}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 18,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                ),
              const SizedBox(height: 18),
              SectionHeader(
                title: 'KYC overview',
                subtitle: pendingProviders.isEmpty
                    ? 'No provider verification requests are waiting.'
                    : '${pendingProviders.length} provider(s) awaiting document review.',
                icon: Icons.verified_user_rounded,
                actionLabel: 'Review providers',
                onAction: () => _goTo(3),
              ),
              const SizedBox(height: 8),
              if (pendingProviders.isEmpty)
                SoftCard(
                  padding: const EdgeInsets.all(12),
                  onTap: () => _goTo(3),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.verified_user_outlined,
                        color: ServiaTheme.success,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'All provider KYC checks are up to date.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, size: 18),
                    ],
                  ),
                )
              else
                ...pendingProviders.take(3).map(
                      (p) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: SoftCard(
                          padding: const EdgeInsets.all(12),
                          onTap: () => _goTo(3),
                          child: Row(
                            children: [
                              AvatarInitials(
                                name: '${p['full_name'] ?? 'Provider'}',
                                size: 36,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${p['full_name'] ?? 'Provider'}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      '${p['service_area'] ?? 'Area not set'} • ${p['experience_years'] ?? 0} yrs experience',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const StatusBadge('PENDING',
                                  label: 'KYC PENDING'),
                            ],
                          ),
                        ),
                      ),
                    ),
              const SizedBox(height: 18),
              SectionHeader(
                title: 'Recent activity',
                subtitle: 'Latest entries from the local audit log',
                icon: Icons.history_rounded,
                actionLabel: 'All logs',
                onAction: () => _goTo(8),
              ),
              const SizedBox(height: 8),
              if (recentLogs.isEmpty)
                SoftCard(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'No activity has been recorded yet.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                ...recentLogs.map(
                  (l) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SoftCard(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: ServiaTheme.info.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: const Icon(
                              Icons.bolt_rounded,
                              color: ServiaTheme.info,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${l['action'] ?? 'activity'}'
                                      .replaceAll('_', ' '),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                  ),
                                ),
                                Text(
                                  '${l['entity_type'] ?? 'system'} • ${l['actor_role'] ?? 'system'} • ${fmtDate('${l['created_at']}')}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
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
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              SectionHeader(
                title: 'Top services',
                icon: Icons.local_fire_department_rounded,
                actionLabel: 'Manage services',
                onAction: () => _goTo(2),
              ),
              const SizedBox(height: 8),
              if (top.isEmpty)
                const EmptyState(
                  icon: Icons.design_services_rounded,
                  title: 'No service bookings yet',
                  subtitle:
                      'The most booked services and their demo revenue will appear here.',
                )
              else
                ...top.map(
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SoftCard(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: ServiaTheme.orangeSoftTint,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: const Icon(
                              Icons.home_repair_service_rounded,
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
                                  '${r['service_name']}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  '${r['cnt']} booking(s)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            fmtMoney(
                              (r['revenue'] as num?)?.toDouble() ?? 0,
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              color: ServiaTheme.orange,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _attentionTile({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.25)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, color: color, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _exportSummaryPdf(
    Map<String, Object?> stats,
    List<Map<String, Object?>> top,
  ) async {
    try {
      final doc = await PdfService.simpleReport(
        'Servia Admin Summary (DEMO)',
        ['Metric', 'Value'],
        [
          ['Customers', '${stats['totalCustomers'] ?? 0}'],
          ['Providers', '${stats['totalProviders'] ?? 0}'],
          ['Pending KYC', '${stats['pendingKyc'] ?? 0}'],
          ['Total bookings', '${stats['totalBookings'] ?? 0}'],
          ['Active bookings', '${stats['activeBookings'] ?? 0}'],
          ['Completed', '${stats['completedBookings'] ?? 0}'],
          ['Cancelled', '${stats['cancelledBookings'] ?? 0}'],
          ['Demo revenue', '${stats['demoRevenue'] ?? 0}'],
          ['Refund amount', '${stats['refundAmount'] ?? 0}'],
          ['Open tickets', '${stats['openTickets'] ?? 0}'],
          ...top.map(
            (t) => [
              'Top: ${t['service_name']}',
              '${t['cnt']} bookings / ${t['revenue']}',
            ],
          ),
        ],
        note:
            'DEMO report generated locally from SQLite. All revenue and refund amounts are simulated.',
      );
      await PdfService.sharePdf('servia-admin-summary.pdf', doc);
    } catch (e) {
      if (mounted) {
        showServiaSnack(context, 'Could not create summary PDF: $e',
            error: true);
      }
    }
  }

  // -------------------------------------------------------------------------
  // BOOKINGS
  // -------------------------------------------------------------------------

  Widget _bookingsPage() {
    final db = ref.read(dbProvider);
    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: FutureBuilder<List<Map<String, Object?>>>(
        future: db.getBookings(),
        builder: (context, snap) {
          final all = snap.data ?? const <Map<String, Object?>>[];
          final q = _bookingQuery.trim().toLowerCase();
          final filtered = all.where((b) {
            final status = '${b['status']}';
            final unassigned = (b['provider_user_id'] as num?) == null &&
                status == 'REQUESTED';
            final matches = switch (_bookingFilter) {
              'UNASSIGNED' => unassigned,
              'ACTIVE' => [
                  'ASSIGNED',
                  'ACCEPTED',
                  'ARRIVED',
                  'IN_PROGRESS',
                ].contains(status),
              'COMPLETED' => status == 'COMPLETED',
              'CANCELLED' => ['CANCELLED', 'REJECTED'].contains(status),
              _ => true,
            };
            if (!matches) return false;
            if (q.isEmpty) return true;
            return '${b['service_name']} ${b['booking_number'] ?? ''} ${b['customer_name'] ?? ''} ${b['provider_name'] ?? ''} ${b['customer_phone'] ?? ''}'
                .toLowerCase()
                .contains(q);
          }).toList();
          int count(bool Function(Map<String, Object?>) test) =>
              all.where(test).length;
          final unassignedCount = count(
            (b) =>
                (b['provider_user_id'] as num?) == null &&
                '${b['status']}' == 'REQUESTED',
          );
          final activeCount = count(
            (b) => ['ASSIGNED', 'ACCEPTED', 'ARRIVED', 'IN_PROGRESS']
                .contains('${b['status']}'),
          );
          final completedCount = count((b) => '${b['status']}' == 'COMPLETED');
          final cancelledCount = count(
            (b) => ['CANCELLED', 'REJECTED'].contains('${b['status']}'),
          );
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
            children: [
              PageHeader(
                title: 'Bookings',
                subtitle:
                    'Assign providers, track timelines, cancel and download demo invoices.',
                icon: Icons.receipt_long_rounded,
                actions: [
                  _notificationsButton(),
                  IconButton.filledTonal(
                    tooltip: 'Refresh bookings',
                    onPressed: () => setState(() {}),
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText:
                      'Search by service, booking no, customer or provider',
                ),
                onChanged: (v) => setState(() => _bookingQuery = v),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoicePill(
                      label: 'All (${all.length})',
                      selected: _bookingFilter == 'ALL',
                      onTap: () => setState(() => _bookingFilter = 'ALL'),
                    ),
                    const SizedBox(width: 8),
                    ChoicePill(
                      label: 'Unassigned ($unassignedCount)',
                      selected: _bookingFilter == 'UNASSIGNED',
                      onTap: () =>
                          setState(() => _bookingFilter = 'UNASSIGNED'),
                    ),
                    const SizedBox(width: 8),
                    ChoicePill(
                      label: 'Active ($activeCount)',
                      selected: _bookingFilter == 'ACTIVE',
                      onTap: () => setState(() => _bookingFilter = 'ACTIVE'),
                    ),
                    const SizedBox(width: 8),
                    ChoicePill(
                      label: 'Completed ($completedCount)',
                      selected: _bookingFilter == 'COMPLETED',
                      onTap: () => setState(() => _bookingFilter = 'COMPLETED'),
                    ),
                    const SizedBox(width: 8),
                    ChoicePill(
                      label: 'Cancelled ($cancelledCount)',
                      selected: _bookingFilter == 'CANCELLED',
                      onTap: () => setState(() => _bookingFilter = 'CANCELLED'),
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
                  icon: Icons.receipt_long_rounded,
                  title: 'No bookings yet',
                  subtitle:
                      'Customer bookings will appear here for provider assignment and monitoring.',
                )
              else if (filtered.isEmpty)
                const EmptyState(
                  icon: Icons.filter_alt_off_rounded,
                  title: 'No matching bookings',
                  subtitle: 'Try a different filter or search term.',
                )
              else
                ...filtered.map(_adminBookingCard),
            ],
          );
        },
      ),
    );
  }

  Widget _adminBookingCard(Map<String, Object?> b) {
    final status = '${b['status']}';
    final closed = ['COMPLETED', 'CANCELLED', 'REJECTED'].contains(status);
    final unassigned =
        (b['provider_user_id'] as num?) == null && status == 'REQUESTED';
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${b['service_name']} • #${b['booking_number'] ?? shortId('${b['id']}')}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 15.5,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(status),
              ],
            ),
            const SizedBox(height: 8),
            DetailRow(
              label: 'Customer',
              value: '${b['customer_name']} • ${b['customer_phone']}',
              icon: Icons.person_outline_rounded,
            ),
            DetailRow(
              label: 'Provider',
              value: '${b['provider_name'] ?? 'Unassigned'}',
              icon: Icons.engineering_outlined,
            ),
            DetailRow(
              label: 'Schedule',
              value:
                  '${fmtDateShort('${b['scheduled_date']}')} • ${b['scheduled_slot']}',
              icon: Icons.schedule_outlined,
            ),
            DetailRow(
              label: 'Address',
              value: '${b['address_text']}',
              icon: Icons.location_on_outlined,
            ),
            DetailRow(
              label: 'Amount',
              value:
                  '${fmtMoney((b['total_amount'] as num?)?.toDouble() ?? 0)} (demo)',
              icon: Icons.currency_rupee_rounded,
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusBadge(
                  '${b['payment_status'] ?? 'PENDING'}',
                  label:
                      '${b['payment_status'] ?? 'PENDING'} • ${b['payment_method'] ?? '-'}',
                ),
                if ('${b['coupon_code'] ?? ''}'.trim().isNotEmpty)
                  StatusBadge(
                    'ACTIVE',
                    label: 'COUPON ${b['coupon_code']}',
                  ),
                if ('${b['reschedule_count'] ?? 0}' != '0')
                  StatusBadge(
                    'PENDING',
                    label: 'RESCHEDULED ${b['reschedule_count']}x',
                  ),
              ],
            ),
            if ('${b['cancel_reason'] ?? ''}'.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Cancel reason: ${b['cancel_reason']}',
                  style:
                      TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                ),
              ),
            if ('${b['reject_reason'] ?? ''}'.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  'Last decline reason: ${b['reject_reason']}',
                  style:
                      TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                ),
              ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (!closed)
                  ElevatedButton.icon(
                    onPressed: () => _assignProvider(b),
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                    label: Text(
                      (b['provider_user_id'] as num?) == null
                          ? 'Assign provider'
                          : 'Reassign provider',
                    ),
                  ),
                if (unassigned)
                  OutlinedButton.icon(
                    onPressed: () => _autoAssignBooking(b),
                    icon: const Icon(Icons.auto_fix_high_rounded, size: 16),
                    label: const Text('Auto-assign'),
                  ),
                if (!closed)
                  OutlinedButton.icon(
                    onPressed: () => showDispatchPreviewSheet(
                      context,
                      ref,
                      booking: b,
                      onChanged: () => setState(() {}),
                    ),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                    label: const Text('Preview dispatch'),
                  ),
                if (!closed)
                  OutlinedButton.icon(
                    onPressed: () => _adminCancelBooking(b),
                    icon: const Icon(Icons.cancel_outlined, size: 16),
                    label: const Text('Cancel'),
                  ),
                OutlinedButton.icon(
                  onPressed: () => showTimelineSheet(context, b, showOtp: true),
                  icon: const Icon(Icons.timeline_rounded, size: 16),
                  label: const Text('Details & timeline'),
                ),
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

  Future<void> _assignProvider(Map<String, Object?> b) async {
    final db = ref.read(dbProvider);
    final providers = await db.getAllProvidersWithProfile();
    final approved = providers
        .where((p) => '${p['verification_status']}' == 'APPROVED')
        .toList();
    if (!mounted) return;
    if (approved.isEmpty) {
      showServiaSnack(
        context,
        'No approved providers available. Approve a provider in the Providers tab first.',
        error: true,
      );
      return;
    }
    final chosen = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Assign provider • #${b['booking_number'] ?? ''}'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: approved
                  .map(
                    (p) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: SoftCard(
                        padding: const EdgeInsets.all(12),
                        onTap: () => Navigator.pop(ctx, p['id'] as int),
                        child: Row(
                          children: [
                            AvatarInitials(
                              name: '${p['full_name'] ?? 'P'}',
                              size: 38,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${p['full_name']}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    '${p['service_area'] ?? '-'} • ${(p['rating'] as num?)?.toStringAsFixed(1) ?? '0.0'} ★ • ${p['experience_years'] ?? 0} yrs',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: Theme.of(ctx)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded),
                          ],
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (chosen == null) return;
    final err = await db.manualAssignProvider(
      bookingId: '${b['id']}',
      providerUserId: chosen,
      adminUserId: ref.read(sessionProvider).userId!,
    );
    if (!mounted) return;
    showServiaSnack(context, err ?? 'Provider assigned.', error: err != null);
    setState(() {});
  }

  Future<void> _autoAssignBooking(Map<String, Object?> b) async {
    final chosen = await ref.read(dbProvider).autoAssignProvider('${b['id']}');
    if (!mounted) return;
    showServiaSnack(
      context,
      chosen == null
          ? 'No available approved provider found (online, unblocked, with capacity).'
          : 'Auto-assigned to ${chosen['full_name']}.',
      error: chosen == null,
    );
    setState(() {});
  }

  Future<void> _adminCancelBooking(Map<String, Object?> b) async {
    final reasonCtrl = TextEditingController(text: 'Cancelled by admin');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel booking?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Booking #${b['booking_number']} for ${b['service_name']} will be cancelled and both customer and provider will be notified. Demo payments are not reversed automatically.',
            ),
            const SizedBox(height: 10),
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(labelText: 'Reason'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep booking'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel booking'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final err = await ref.read(dbProvider).cancelBooking(
          '${b['id']}',
          reason: reasonCtrl.text.trim().isEmpty
              ? 'Cancelled by admin'
              : reasonCtrl.text.trim(),
          actorRole: 'admin',
          actorUserId: ref.read(sessionProvider).userId,
        );
    if (!mounted) return;
    showServiaSnack(context, err ?? 'Booking cancelled.', error: err != null);
    setState(() {});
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
  // SERVICES & CATEGORIES
  // -------------------------------------------------------------------------

  Future<Map<String, Object?>> _loadServicesData() async {
    final db = ref.read(dbProvider);
    final cats = await db.getCategories();
    final svcs = await db.getServices();
    return {'cats': cats, 'svcs': svcs};
  }

  Widget _servicesPage() {
    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: FutureBuilder<Map<String, Object?>>(
        future: _loadServicesData(),
        builder: (context, snap) {
          final cats =
              (snap.data?['cats'] as List?)?.cast<Map<String, Object?>>() ??
                  const <Map<String, Object?>>[];
          final svcs =
              (snap.data?['svcs'] as List?)?.cast<Map<String, Object?>>() ??
                  const <Map<String, Object?>>[];
          final catNames = [
            'All Services',
            ...cats.map((c) => '${c['name']}'),
          ];
          if (!catNames.contains(_serviceCategory)) {
            _serviceCategory = 'All Services';
          }
          final q = _serviceQuery.trim().toLowerCase();
          final filteredSvcs = svcs.where((s) {
            if (_serviceCategory != 'All Services' &&
                '${s['category_name']}' != _serviceCategory) {
              return false;
            }
            if (q.isEmpty) return true;
            return '${s['name']} ${s['description'] ?? ''} ${s['category_name']}'
                .toLowerCase()
                .contains(q);
          }).toList();
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
            children: [
              PageHeader(
                title: 'Services & categories',
                subtitle:
                    'Manage the service catalogue customers can browse and book.',
                icon: Icons.design_services_rounded,
                actions: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      await _editCategory();
                      setState(() {});
                    },
                    icon:
                        const Icon(Icons.create_new_folder_outlined, size: 18),
                    label: const Text('Add category'),
                  ),
                  ElevatedButton.icon(
                    onPressed: () async {
                      await _editService(cats: cats);
                      setState(() {});
                    },
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add service'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SectionHeader(
                title: 'Categories (${cats.length})',
                icon: Icons.category_rounded,
              ),
              const SizedBox(height: 8),
              if (cats.isEmpty)
                const EmptyState(
                  icon: Icons.category_outlined,
                  title: 'No categories yet',
                  subtitle: 'Add a category before creating services.',
                )
              else
                ResponsiveGrid(
                  minItemWidth: 270,
                  children: cats.map(_categoryCard).toList(),
                ),
              const SizedBox(height: 18),
              SectionHeader(
                title: 'Services (${svcs.length})',
                icon: Icons.home_repair_service_rounded,
              ),
              const SizedBox(height: 8),
              TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Search services by name or description',
                ),
                onChanged: (v) => setState(() => _serviceQuery = v),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final n in catNames)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoicePill(
                          label: n,
                          icon: n == 'All Services'
                              ? Icons.apps_rounded
                              : categoryIconFor(n),
                          selected: _serviceCategory == n,
                          onTap: () => setState(() => _serviceCategory = n),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (snap.connectionState == ConnectionState.waiting)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (svcs.isEmpty)
                EmptyState(
                  icon: Icons.design_services_rounded,
                  title: 'No services yet',
                  subtitle:
                      'Add your first service so customers can start booking.',
                  actionLabel: 'Add service',
                  onAction: () async {
                    await _editService(cats: cats);
                    setState(() {});
                  },
                )
              else if (filteredSvcs.isEmpty)
                const EmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'No matching services',
                  subtitle: 'Try another category or search term.',
                )
              else
                ResponsiveGrid(
                  minItemWidth: 300,
                  children: filteredSvcs
                      .map((s) => _adminServiceCard(s, cats))
                      .toList(),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _categoryCard(Map<String, Object?> c) {
    final active = c['is_active'] == 1;
    final scheme = Theme.of(context).colorScheme;
    return SoftCard(
      padding: const EdgeInsets.all(13),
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
                  categoryIconFor('${c['icon'] ?? ''} ${c['name']}'),
                  color: ServiaTheme.teal,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${c['name']}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 14.5,
                  ),
                ),
              ),
              StatusBadge(
                active ? 'ACTIVE' : 'INACTIVE',
                label: active ? 'ACTIVE' : 'INACTIVE',
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${c['description'] ?? 'No description'}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                tooltip: 'Edit category',
                visualDensity: VisualDensity.compact,
                onPressed: () async {
                  await _editCategory(existing: c);
                  setState(() {});
                },
                icon: const Icon(Icons.edit_outlined, size: 20),
              ),
              IconButton(
                tooltip: 'Delete category',
                visualDensity: VisualDensity.compact,
                onPressed: () => _deleteCategory(c),
                icon: const Icon(Icons.delete_outline, size: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _adminServiceCard(
    Map<String, Object?> s,
    List<Map<String, Object?>> cats,
  ) {
    final active = s['is_active'] == 1;
    final scheme = Theme.of(context).colorScheme;
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: ServiaTheme.orangeSoftTint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  categoryIconFor('${s['category_name']}'),
                  color: ServiaTheme.teal,
                  size: 21,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${s['name']}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14.5,
                      ),
                    ),
                    Text(
                      '${s['category_name']} • ${s['duration_minutes']} mins',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              StatusBadge(
                active ? 'ACTIVE' : 'INACTIVE',
                label: active ? 'ACTIVE' : 'HIDDEN',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${s['description'] ?? ''}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.35,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.star_rounded, color: Colors.amber, size: 17),
              const SizedBox(width: 3),
              Text(
                '${((s['rating'] as num?)?.toDouble() ?? 0).toStringAsFixed(1)} (${s['review_count'] ?? 0})',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                fmtMoney((s['price'] as num?)?.toDouble() ?? 0),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: ServiaTheme.orange,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await _editService(existing: s, cats: cats);
                    setState(() {});
                  },
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Edit'),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: active ? 'Hide service' : 'Show service',
                onPressed: () => _toggleServiceActive(s),
                icon: Icon(
                  active
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
              ),
              IconButton(
                tooltip: 'Delete service',
                onPressed: () => _deleteService(s),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _editCategory({Map<String, Object?>? existing}) async {
    final name = TextEditingController(text: '${existing?['name'] ?? ''}');
    final desc =
        TextEditingController(text: '${existing?['description'] ?? ''}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Add category' : 'Edit category'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(
                  labelText: 'Category name',
                  prefixIcon: Icon(Icons.category_outlined),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: desc,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Description',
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
    final n = name.text.trim();
    if (n.length < 2) {
      if (mounted) {
        showServiaSnack(context, 'Category name must be at least 2 characters.',
            error: true);
      }
      return;
    }
    final db = ref.read(dbProvider);
    await db.upsertCategory({
      'id': existing?['id'] ?? db.newId(),
      'name': n,
      'description': desc.text.trim(),
      'icon': existing?['icon'] ?? 'home_repair_service',
      'image': existing?['image'],
      'sort_order': existing?['sort_order'] ?? 99,
      'is_active': existing?['is_active'] ?? 1,
      'created_at': existing?['created_at'] ?? DateTime.now().toIso8601String(),
    });
    if (mounted) {
      showServiaSnack(
        context,
        existing == null ? 'Category "$n" added.' : 'Category "$n" updated.',
      );
    }
  }

  Future<void> _deleteCategory(Map<String, Object?> c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete category?'),
        content: Text(
          'Delete "${c['name']}"? Existing services and bookings keep their category name, but this category will no longer appear in browsing filters.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(dbProvider).deleteCategory('${c['id']}');
    if (!mounted) return;
    showServiaSnack(context, 'Category deleted.');
    setState(() {});
  }

  Future<void> _editService({
    Map<String, Object?>? existing,
    required List<Map<String, Object?>> cats,
  }) async {
    if (cats.isEmpty) {
      showServiaSnack(context, 'Add a category first before adding services.',
          error: true);
      return;
    }
    final fallbackCat = '${existing?['category_name'] ?? cats.first['name']}';
    final name = TextEditingController(text: '${existing?['name'] ?? ''}');
    final desc =
        TextEditingController(text: '${existing?['description'] ?? ''}');
    final price = TextEditingController(text: '${existing?['price'] ?? ''}');
    final duration =
        TextEditingController(text: '${existing?['duration_minutes'] ?? 60}');
    final warranty =
        TextEditingController(text: '${existing?['warranty'] ?? ''}');
    final inclusions =
        TextEditingController(text: '${existing?['inclusions'] ?? ''}');
    final exclusions =
        TextEditingController(text: '${existing?['exclusions'] ?? ''}');
    String category = fallbackCat;
    bool active = (existing?['is_active'] as num?)?.toInt() != 0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(existing == null ? 'Add service' : 'Edit service'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Category',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final c in cats)
                        ChoicePill(
                          label: '${c['name']}',
                          selected: category == '${c['name']}',
                          onTap: () => setD(() => category = '${c['name']}'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'Name'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: desc,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Description'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: price,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Price (₹)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: duration,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Duration (mins)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: warranty,
                    decoration: const InputDecoration(
                      labelText: 'Warranty (e.g. 30 days)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: inclusions,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Inclusions'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: exclusions,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Exclusions'),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: active,
                    onChanged: (v) => setD(() => active = v),
                    title: const Text('Visible to customers'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save service'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    if (name.text.trim().length < 2) {
      if (mounted) {
        showServiaSnack(context, 'Service name must be at least 2 characters.',
            error: true);
      }
      return;
    }
    final priceVal = double.tryParse(price.text.trim()) ?? 0;
    if (priceVal <= 0) {
      if (mounted) {
        showServiaSnack(context, 'Enter a valid price greater than 0.',
            error: true);
      }
      return;
    }
    final db = ref.read(dbProvider);
    final now = DateTime.now().toIso8601String();
    await db.upsertService({
      'id': existing?['id'] ?? db.newId(),
      'category_id': cats.firstWhere(
        (c) => '${c['name']}' == category,
        orElse: () => cats.first,
      )['id'],
      'category_name': category,
      'name': name.text.trim(),
      'description': desc.text.trim(),
      'image': existing?['image'],
      'price': priceVal,
      'duration_minutes': int.tryParse(duration.text.trim()) ?? 60,
      'warranty': warranty.text.trim(),
      'inclusions': inclusions.text.trim(),
      'exclusions': exclusions.text.trim(),
      'availability': existing?['availability'] ?? 'Available',
      'is_active': active ? 1 : 0,
      'rating': existing?['rating'] ?? 4.5,
      'review_count': existing?['review_count'] ?? 0,
      'created_at': existing?['created_at'] ?? now,
      'updated_at': now,
    });
    if (mounted) {
      showServiaSnack(
        context,
        existing == null
            ? 'Service "${name.text.trim()}" added.'
            : 'Service "${name.text.trim()}" updated.',
      );
    }
  }

  Future<void> _toggleServiceActive(Map<String, Object?> s) async {
    final active = s['is_active'] == 1;
    final m = Map<String, Object?>.from(s);
    m['is_active'] = active ? 0 : 1;
    m['updated_at'] = DateTime.now().toIso8601String();
    await ref.read(dbProvider).upsertService(m);
    if (!mounted) return;
    showServiaSnack(
      context,
      active ? 'Service hidden from customers.' : 'Service is now visible.',
    );
    setState(() {});
  }

  Future<void> _deleteService(Map<String, Object?> s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete service?'),
        content: Text(
          'Remove "${s['name']}" from the catalogue? Existing bookings keep their history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(dbProvider).deleteService('${s['id']}');
    if (!mounted) return;
    showServiaSnack(context, 'Service deleted.');
    setState(() {});
  }

  // -------------------------------------------------------------------------
  // PROVIDERS & KYC
  // -------------------------------------------------------------------------

  Widget _providersPage() {
    final db = ref.read(dbProvider);
    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: FutureBuilder<List<Map<String, Object?>>>(
        future: db.getAllProvidersWithProfile(),
        builder: (context, snap) {
          final all = snap.data ?? const <Map<String, Object?>>[];
          final filtered = all.where((p) {
            final v = '${p['verification_status'] ?? 'PENDING'}';
            return switch (_providerFilter) {
              'PENDING' => v == 'PENDING',
              'APPROVED' => v == 'APPROVED',
              'REJECTED' => v == 'REJECTED' || v == 'SUSPENDED',
              _ => true,
            };
          }).toList();
          int count(String v) => all
              .where((p) => '${p['verification_status'] ?? 'PENDING'}' == v)
              .length;
          final pendingCount = count('PENDING');
          final approvedCount = count('APPROVED');
          final blockedCount = count('REJECTED') + count('SUSPENDED');
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
            children: [
              PageHeader(
                title: 'Providers & KYC',
                subtitle:
                    'Review verification, KYC documents, availability and account status.',
                icon: Icons.engineering_rounded,
                actions: [
                  _notificationsButton(),
                  IconButton.filledTonal(
                    tooltip: 'Refresh providers',
                    onPressed: () => setState(() {}),
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoicePill(
                      label: 'All (${all.length})',
                      selected: _providerFilter == 'ALL',
                      onTap: () => setState(() => _providerFilter = 'ALL'),
                    ),
                    const SizedBox(width: 8),
                    ChoicePill(
                      label: 'Pending KYC ($pendingCount)',
                      selected: _providerFilter == 'PENDING',
                      onTap: () => setState(() => _providerFilter = 'PENDING'),
                    ),
                    const SizedBox(width: 8),
                    ChoicePill(
                      label: 'Approved ($approvedCount)',
                      selected: _providerFilter == 'APPROVED',
                      onTap: () => setState(() => _providerFilter = 'APPROVED'),
                    ),
                    const SizedBox(width: 8),
                    ChoicePill(
                      label: 'Rejected / Suspended ($blockedCount)',
                      selected: _providerFilter == 'REJECTED',
                      onTap: () => setState(() => _providerFilter = 'REJECTED'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (snap.connectionState == ConnectionState.waiting)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (all.isEmpty)
                const EmptyState(
                  icon: Icons.engineering_outlined,
                  title: 'No providers registered',
                  subtitle:
                      'Providers who sign up from the Provider login tab will appear here for verification.',
                )
              else if (filtered.isEmpty)
                const EmptyState(
                  icon: Icons.filter_alt_off_rounded,
                  title: 'No providers in this filter',
                  subtitle: 'Try another verification status filter.',
                )
              else
                ...filtered.map(_providerCard),
            ],
          );
        },
      ),
    );
  }

  Widget _providerCard(Map<String, Object?> p) {
    final id = p['id'] as int;
    final verification = '${p['verification_status'] ?? 'PENDING'}';
    final blocked = p['is_blocked'] == 1;
    final active = p['is_active'] == 1;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AvatarInitials(
                    name: '${p['full_name'] ?? 'Provider'}', size: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${p['full_name']} (${p['username'] ?? ''})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15.5,
                        ),
                      ),
                      Text(
                        '${p['phone']} • ${p['email'] ?? 'No email'}',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(verification, label: 'KYC $verification'),
              ],
            ),
            const SizedBox(height: 8),
            DetailRow(
              label: 'Area',
              value: '${p['service_area'] ?? '-'}',
              icon: Icons.location_on_outlined,
            ),
            DetailRow(
              label: 'Experience',
              value:
                  '${p['experience_years'] ?? 0} years • Rating ${((p['rating'] as num?)?.toDouble() ?? 0).toStringAsFixed(1)} ★',
              icon: Icons.workspace_premium_outlined,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                StatusBadge(
                  active ? 'ACTIVE' : 'INACTIVE',
                  label: active ? 'ACCOUNT ACTIVE' : 'DEACTIVATED',
                ),
                if (blocked) const StatusBadge('SUSPENDED', label: 'BLOCKED'),
                StatusBadge(
                  p['is_available'] == 1 ? 'ACTIVE' : 'INACTIVE',
                  label: p['is_available'] == 1 ? 'ONLINE' : 'OFFLINE',
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (verification != 'APPROVED')
                  ElevatedButton.icon(
                    onPressed: () => _setVerification(p, 'APPROVED'),
                    icon: const Icon(Icons.verified_rounded, size: 17),
                    label: const Text('Approve'),
                  ),
                if (verification != 'REJECTED')
                  OutlinedButton.icon(
                    onPressed: () => _setVerification(p, 'REJECTED'),
                    icon: const Icon(Icons.block_rounded, size: 16),
                    label: const Text('Reject'),
                  ),
                if (verification != 'SUSPENDED')
                  OutlinedButton.icon(
                    onPressed: () => _setVerification(p, 'SUSPENDED'),
                    icon: const Icon(Icons.pause_circle_outline_rounded,
                        size: 16),
                    label: const Text('Suspend'),
                  ),
                OutlinedButton.icon(
                  onPressed: () => _viewProviderDocs(p),
                  icon: const Icon(Icons.folder_shared_outlined, size: 16),
                  label: const Text('KYC docs'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    if (!blocked) {
                      final ok = await _confirm(
                        title: 'Block provider?',
                        message:
                            '${p['full_name']} will be blocked and signed out of all devices until unblocked.',
                        confirmLabel: 'Block',
                      );
                      if (!ok || !mounted) return;
                    }
                    final err = await ref.read(dbProvider).setUserFlags(
                          adminUserId: ref.read(sessionProvider).userId!,
                          userId: id,
                          blocked: !blocked,
                        );
                    if (!mounted) return;
                    showServiaSnack(
                      context,
                      err ??
                          (blocked
                              ? '${p['full_name']} unblocked.'
                              : '${p['full_name']} blocked and signed out.'),
                      error: err != null,
                    );
                    setState(() {});
                  },
                  icon: Icon(
                    blocked ? Icons.lock_open_rounded : Icons.lock_outline,
                    size: 16,
                  ),
                  label: Text(blocked ? 'Unblock' : 'Block'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    if (active) {
                      final ok = await _confirm(
                        title: 'Deactivate provider?',
                        message:
                            '${p['full_name']} will be signed out and unable to log in until reactivated.',
                        confirmLabel: 'Deactivate',
                      );
                      if (!ok || !mounted) return;
                    }
                    final err = await ref.read(dbProvider).setUserFlags(
                          adminUserId: ref.read(sessionProvider).userId!,
                          userId: id,
                          active: !active,
                        );
                    if (!mounted) return;
                    showServiaSnack(
                      context,
                      err ??
                          (active
                              ? '${p['full_name']} deactivated.'
                              : '${p['full_name']} activated.'),
                      error: err != null,
                    );
                    setState(() {});
                  },
                  icon: Icon(
                    active
                        ? Icons.person_off_outlined
                        : Icons.person_outline_rounded,
                    size: 16,
                  ),
                  label: Text(active ? 'Deactivate' : 'Activate'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _setVerification(Map<String, Object?> p, String status) async {
    final note = switch (status) {
      'APPROVED' => 'Approved by admin',
      'REJECTED' => 'Rejected by admin (demo)',
      _ => 'Suspended by admin',
    };
    if (status != 'APPROVED') {
      final name = '${p['full_name'] ?? 'This provider'}';
      final ok = await _confirm(
        title: status == 'REJECTED'
            ? 'Reject KYC verification?'
            : 'Suspend provider?',
        message: status == 'REJECTED'
            ? '$name will be marked as KYC rejected and will not receive new jobs until re-approved.'
            : '$name will be suspended and hidden from auto-assignment until reinstated.',
        confirmLabel: status == 'REJECTED' ? 'Reject' : 'Suspend',
      );
      if (!ok || !mounted) return;
    }
    final err = await ref.read(dbProvider).setProviderVerification(
          userId: p['id'] as int,
          status: status,
          note: note,
          adminUserId: ref.read(sessionProvider).userId!,
        );
    if (!mounted) return;
    showServiaSnack(
      context,
      err ?? '${p['full_name']} verification set to $status.',
      error: err != null,
    );
    setState(() {});
  }

  void _viewProviderDocs(Map<String, Object?> p) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.72,
        child: _ProviderDocsSheet(
          userId: p['id'] as int,
          providerName: '${p['full_name']}',
        ),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  // -------------------------------------------------------------------------
  // USERS
  // -------------------------------------------------------------------------

  Widget _usersPage() {
    final db = ref.read(dbProvider);
    final myId = ref.watch(sessionProvider).userId;
    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: FutureBuilder<List<Map<String, Object?>>>(
        future: db.listUsers(),
        builder: (context, snap) {
          final all = snap.data ?? const <Map<String, Object?>>[];
          final q = _userQuery.trim().toLowerCase();
          final filtered = all.where((u) {
            if (_userRoleFilter != 'ALL' && '${u['role']}' != _userRoleFilter) {
              return false;
            }
            if (q.isEmpty) return true;
            return '${u['full_name']} ${u['username'] ?? ''} ${u['phone'] ?? ''} ${u['email'] ?? ''}'
                .toLowerCase()
                .contains(q);
          }).toList();
          int roleCount(String r) =>
              all.where((u) => '${u['role']}' == r).length;
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
            children: [
              PageHeader(
                title: 'Users',
                subtitle:
                    'Create accounts and manage access. Every user logs in from the matching role tab.',
                icon: Icons.people_alt_rounded,
                actions: [
                  _notificationsButton(),
                  ElevatedButton.icon(
                    onPressed: () async {
                      await _addUser();
                      setState(() {});
                    },
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                    label: const Text('Add user'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Search users by name, username, phone or email',
                ),
                onChanged: (v) => setState(() => _userQuery = v),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoicePill(
                      label: 'All (${all.length})',
                      selected: _userRoleFilter == 'ALL',
                      onTap: () => setState(() => _userRoleFilter = 'ALL'),
                    ),
                    const SizedBox(width: 8),
                    ChoicePill(
                      label: 'Customers (${roleCount('customer')})',
                      selected: _userRoleFilter == 'customer',
                      onTap: () => setState(() => _userRoleFilter = 'customer'),
                    ),
                    const SizedBox(width: 8),
                    ChoicePill(
                      label: 'Providers (${roleCount('provider')})',
                      selected: _userRoleFilter == 'provider',
                      onTap: () => setState(() => _userRoleFilter = 'provider'),
                    ),
                    const SizedBox(width: 8),
                    ChoicePill(
                      label: 'Admins (${roleCount('admin')})',
                      selected: _userRoleFilter == 'admin',
                      onTap: () => setState(() => _userRoleFilter = 'admin'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (snap.connectionState == ConnectionState.waiting)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (all.isEmpty)
                const EmptyState(
                  icon: Icons.people_outline_rounded,
                  title: 'No users found',
                  subtitle: 'Create the first user with the Add user button.',
                )
              else if (filtered.isEmpty)
                const EmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'No matching users',
                  subtitle: 'Try another role filter or search term.',
                )
              else
                ...filtered.map((u) => _userCard(u, myId)),
            ],
          );
        },
      ),
    );
  }

  Widget _userCard(Map<String, Object?> u, int? myId) {
    final id = u['id'] as int;
    final isSelf = id == myId;
    final role = '${u['role']}';
    final blocked = u['is_blocked'] == 1;
    final active = u['is_active'] == 1;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AvatarInitials(name: '${u['full_name'] ?? 'User'}', size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '${u['full_name']}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                            ),
                          ),
                          if (isSelf) const StatusBadge('ACTIVE', label: 'YOU'),
                        ],
                      ),
                      Text(
                        '@${u['username'] ?? '-'} • ${u['phone'] ?? '-'}',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      if ('${u['email'] ?? ''}'.trim().isNotEmpty)
                        Text(
                          '${u['email']}',
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _roleBadge(role),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusBadge(
                  active ? 'ACTIVE' : 'INACTIVE',
                  label: active ? 'ACTIVE' : 'DEACTIVATED',
                ),
                if (blocked) const StatusBadge('SUSPENDED', label: 'BLOCKED'),
                Text(
                  'Joined ${fmtDateShort('${u['created_at']}')}',
                  style:
                      TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (isSelf) ...[
                  OutlinedButton.icon(
                    onPressed: () async {
                      await showEditAccountDialog(context, ref);
                      setState(() {});
                    },
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Edit my account'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => showChangePasswordDialog(context, ref),
                    icon: const Icon(Icons.lock_outline_rounded, size: 16),
                    label: const Text('Change password'),
                  ),
                ] else ...[
                  OutlinedButton.icon(
                    onPressed: () => _resetUserPassword(u),
                    icon: const Icon(Icons.key_rounded, size: 16),
                    label: const Text('Reset password'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      if (!blocked) {
                        final ok = await _confirm(
                          title: 'Block user?',
                          message:
                              '${u['full_name']} will be blocked and signed out of all devices until unblocked.',
                          confirmLabel: 'Block',
                        );
                        if (!ok || !mounted) return;
                      }
                      final err = await ref.read(dbProvider).setUserFlags(
                            adminUserId: ref.read(sessionProvider).userId!,
                            userId: id,
                            blocked: !blocked,
                          );
                      if (!mounted) return;
                      showServiaSnack(
                        context,
                        err ??
                            (blocked
                                ? '${u['full_name']} unblocked.'
                                : '${u['full_name']} blocked and signed out.'),
                        error: err != null,
                      );
                      setState(() {});
                    },
                    icon: Icon(
                      blocked ? Icons.lock_open_rounded : Icons.lock_outline,
                      size: 16,
                    ),
                    label: Text(blocked ? 'Unblock' : 'Block'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      if (active) {
                        final ok = await _confirm(
                          title: 'Deactivate user?',
                          message:
                              '${u['full_name']} will be signed out and unable to log in until reactivated.',
                          confirmLabel: 'Deactivate',
                        );
                        if (!ok || !mounted) return;
                      }
                      final err = await ref.read(dbProvider).setUserFlags(
                            adminUserId: ref.read(sessionProvider).userId!,
                            userId: id,
                            active: !active,
                          );
                      if (!mounted) return;
                      showServiaSnack(
                        context,
                        err ??
                            (active
                                ? '${u['full_name']} deactivated.'
                                : '${u['full_name']} activated.'),
                        error: err != null,
                      );
                      setState(() {});
                    },
                    icon: Icon(
                      active
                          ? Icons.person_off_outlined
                          : Icons.person_outline_rounded,
                      size: 16,
                    ),
                    label: Text(active ? 'Deactivate' : 'Activate'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addUser() async {
    final name = TextEditingController();
    final username = TextEditingController();
    final phone = TextEditingController();
    final email = TextEditingController();
    final password = TextEditingController();
    String role = 'customer';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Add user'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Role',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final r in const ['customer', 'provider', 'admin'])
                        ChoicePill(
                          label: r[0].toUpperCase() + r.substring(1),
                          selected: role == r,
                          onTap: () => setD(() => role = r),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'Full name'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: username,
                    decoration: const InputDecoration(labelText: 'Username'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Phone'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email (optional)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: password,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Temporary password (min 6 chars)',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Create user'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final adminId = ref.read(sessionProvider).userId;
    if (adminId == null) return;
    final err = await ref.read(dbProvider).adminCreateUser(
          adminUserId: adminId,
          fullName: name.text.trim(),
          phone: phone.text.trim(),
          email: email.text.trim(),
          password: password.text,
          role: role,
          username: username.text.trim(),
        );
    if (!mounted) return;
    showServiaSnack(
      context,
      err ?? 'User created. They can now log in from the $role login tab.',
      error: err != null,
    );
  }

  Future<void> _resetUserPassword(Map<String, Object?> u) async {
    final pw = TextEditingController();
    final confirm = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Reset password • ${u['full_name']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Sets a new temporary password and signs the user out of all active sessions.',
              style: TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: pw,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'New temporary password (min 6 chars)',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: confirm,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Confirm password'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reset password'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (pw.text != confirm.text || pw.text.length < 6) {
      if (mounted) {
        showServiaSnack(
            context, 'Passwords must match and be at least 6 characters.',
            error: true);
      }
      return;
    }
    final err = await ref.read(dbProvider).adminResetPassword(
          adminUserId: ref.read(sessionProvider).userId!,
          targetUserId: u['id'] as int,
          newPassword: pw.text,
        );
    if (!mounted) return;
    showServiaSnack(
      context,
      err ?? 'Password reset for ${u['full_name']}.',
      error: err != null,
    );
  }

  // -------------------------------------------------------------------------
  // COUPONS
  // -------------------------------------------------------------------------

  Widget _couponsPage() {
    final db = ref.read(dbProvider);
    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: FutureBuilder<List<Map<String, Object?>>>(
        future: db.getCoupons(),
        builder: (context, snap) {
          final list = snap.data ?? const <Map<String, Object?>>[];
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
            children: [
              PageHeader(
                title: 'Coupons',
                subtitle:
                    'Create promo codes that customers can apply at checkout.',
                icon: Icons.local_offer_rounded,
                actions: [
                  _notificationsButton(),
                  ElevatedButton.icon(
                    onPressed: () async {
                      await _editCoupon();
                      setState(() {});
                    },
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add coupon'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (snap.connectionState == ConnectionState.waiting)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (list.isEmpty)
                EmptyState(
                  icon: Icons.local_offer_outlined,
                  title: 'No coupons yet',
                  subtitle:
                      'Create a flat or percentage discount coupon for customers.',
                  actionLabel: 'Add coupon',
                  onAction: () async {
                    await _editCoupon();
                    setState(() {});
                  },
                )
              else
                ...list.map(_couponCard),
            ],
          );
        },
      ),
    );
  }

  Widget _couponCard(Map<String, Object?> c) {
    final active = c['is_active'] == 1;
    final scheme = Theme.of(context).colorScheme;
    final type = '${c['discount_type']}';
    final value = (c['discount_value'] as num?)?.toDouble() ?? 0;
    final offer = type == 'PERCENT'
        ? '${value.toStringAsFixed(value % 1 == 0 ? 0 : 1)}% off'
        : '${fmtMoney(value)} off';
    final maxD = (c['max_discount'] as num?)?.toDouble();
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
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: ServiaTheme.orangeSoftTint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.local_offer_rounded,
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
                        '${c['code']} • $offer',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        '${c['title'] ?? ''}',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusBadge(
                  active ? 'ACTIVE' : 'INACTIVE',
                  label: active ? 'ACTIVE' : 'INACTIVE',
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Min order ${fmtMoney((c['min_booking_amount'] as num?)?.toDouble() ?? 0)}'
              '${maxD != null && maxD > 0 ? ' • Max discount ${fmtMoney(maxD)}' : ''}',
              style:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            Text(
              'Used ${c['used_count'] ?? 0}/${c['usage_limit'] ?? '∞'} • ${c['per_customer_limit'] ?? 1} per customer • Valid till ${fmtDateShort('${c['end_date']}')}',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    await _editCoupon(existing: c);
                    setState(() {});
                  },
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Edit'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _toggleCoupon(c),
                  icon: Icon(
                    active
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 16,
                  ),
                  label: Text(active ? 'Deactivate' : 'Activate'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _deleteCoupon(c),
                  icon: const Icon(Icons.delete_outline, size: 16),
                  label: const Text('Delete'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editCoupon({Map<String, Object?>? existing}) async {
    final code = TextEditingController(text: '${existing?['code'] ?? ''}');
    final title = TextEditingController(text: '${existing?['title'] ?? ''}');
    String type = '${existing?['discount_type'] ?? 'FLAT'}';
    final value =
        TextEditingController(text: '${existing?['discount_value'] ?? ''}');
    final minAmt = TextEditingController(
      text: '${existing?['min_booking_amount'] ?? 0}',
    );
    final maxDisc = TextEditingController(
      text: existing?['max_discount'] == null
          ? ''
          : '${existing?['max_discount']}',
    );
    final limit =
        TextEditingController(text: '${existing?['usage_limit'] ?? 100}');
    final perUser =
        TextEditingController(text: '${existing?['per_customer_limit'] ?? 1}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(existing == null ? 'Add coupon' : 'Edit coupon'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: code,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Coupon code (e.g. WELCOME50)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: title,
                    decoration: const InputDecoration(
                      labelText: 'Title shown to customers',
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Discount type',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ChoicePill(
                        label: 'Flat ₹',
                        selected: type == 'FLAT',
                        onTap: () => setD(() => type = 'FLAT'),
                      ),
                      ChoicePill(
                        label: 'Percent %',
                        selected: type == 'PERCENT',
                        onTap: () => setD(() => type = 'PERCENT'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: value,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: type == 'PERCENT'
                                ? 'Discount percent'
                                : 'Discount amount (₹)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: minAmt,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Min booking (₹)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: maxDisc,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Max discount ₹ (optional)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: limit,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Usage limit',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: perUser,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Per customer limit',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save coupon'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final c = code.text.trim().toUpperCase();
    if (c.length < 3 || title.text.trim().length < 2) {
      if (mounted) {
        showServiaSnack(context, 'Enter a coupon code (3+ chars) and a title.',
            error: true);
      }
      return;
    }
    final val = double.tryParse(value.text.trim()) ?? 0;
    if (val <= 0 || (type == 'PERCENT' && val > 100)) {
      if (mounted) {
        showServiaSnack(
          context,
          type == 'PERCENT'
              ? 'Enter a discount percent between 1 and 100.'
              : 'Enter a discount amount greater than 0.',
          error: true,
        );
      }
      return;
    }
    final db = ref.read(dbProvider);
    final now = DateTime.now();
    await db.upsertCoupon({
      'id': existing?['id'] ?? db.newId(),
      'code': c,
      'title': title.text.trim(),
      'description': title.text.trim(),
      'discount_type': type,
      'discount_value': val,
      'min_booking_amount': double.tryParse(minAmt.text.trim()) ?? 0,
      'max_discount': double.tryParse(maxDisc.text.trim()),
      'start_date': existing?['start_date'] ?? now.toIso8601String(),
      'end_date': existing?['end_date'] ??
          now.add(const Duration(days: 365)).toIso8601String(),
      'usage_limit': int.tryParse(limit.text.trim()) ?? 100,
      'per_customer_limit': int.tryParse(perUser.text.trim()) ?? 1,
      'used_count': existing?['used_count'] ?? 0,
      'is_active': existing?['is_active'] ?? 1,
      'created_at': existing?['created_at'] ?? now.toIso8601String(),
    });
    if (mounted) {
      showServiaSnack(
        context,
        existing == null ? 'Coupon $c created.' : 'Coupon $c updated.',
      );
    }
  }

  Future<void> _toggleCoupon(Map<String, Object?> c) async {
    final active = c['is_active'] == 1;
    final m = Map<String, Object?>.from(c);
    m['is_active'] = active ? 0 : 1;
    await ref.read(dbProvider).upsertCoupon(m);
    if (!mounted) return;
    showServiaSnack(
      context,
      active
          ? 'Coupon ${c['code']} deactivated.'
          : 'Coupon ${c['code']} activated.',
    );
    setState(() {});
  }

  Future<void> _deleteCoupon(Map<String, Object?> c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete coupon?'),
        content: Text(
            'Delete coupon ${c['code']}? Customers will no longer be able to apply it.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(dbProvider).deleteCoupon('${c['id']}');
    if (!mounted) return;
    showServiaSnack(context, 'Coupon ${c['code']} deleted.');
    setState(() {});
  }

  // -------------------------------------------------------------------------
  // REFUNDS
  // -------------------------------------------------------------------------

  Widget _refundsPage() {
    final db = ref.read(dbProvider);
    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: FutureBuilder<List<Map<String, Object?>>>(
        future: db.getRefunds(),
        builder: (context, snap) {
          final all = snap.data ?? const <Map<String, Object?>>[];
          final filtered = all
              .where(
                (r) =>
                    _refundFilter == 'ALL' || '${r['status']}' == _refundFilter,
              )
              .toList();
          int count(String s) => all.where((r) => '${r['status']}' == s).length;
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
            children: [
              PageHeader(
                title: 'Refunds (demo)',
                subtitle:
                    'Approve or reject customer refund requests. Customers are notified of the outcome.',
                icon: Icons.currency_exchange_rounded,
                actions: [
                  _notificationsButton(),
                  IconButton.filledTonal(
                    tooltip: 'Refresh refunds',
                    onPressed: () => setState(() {}),
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const InfoBanner(
                icon: Icons.info_outline_rounded,
                title: 'Demo refunds only',
                message:
                    'Approving a refund updates its status and notifies the customer. No real money is returned to any payment method; approved wallet payments are credited back to the demo wallet balance.',
                color: ServiaTheme.info,
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoicePill(
                      label: 'All (${all.length})',
                      selected: _refundFilter == 'ALL',
                      onTap: () => setState(() => _refundFilter = 'ALL'),
                    ),
                    const SizedBox(width: 8),
                    ChoicePill(
                      label: 'Pending (${count('PENDING')})',
                      selected: _refundFilter == 'PENDING',
                      onTap: () => setState(() => _refundFilter = 'PENDING'),
                    ),
                    const SizedBox(width: 8),
                    ChoicePill(
                      label: 'Approved (${count('APPROVED')})',
                      selected: _refundFilter == 'APPROVED',
                      onTap: () => setState(() => _refundFilter = 'APPROVED'),
                    ),
                    const SizedBox(width: 8),
                    ChoicePill(
                      label: 'Rejected (${count('REJECTED')})',
                      selected: _refundFilter == 'REJECTED',
                      onTap: () => setState(() => _refundFilter = 'REJECTED'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (snap.connectionState == ConnectionState.waiting)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (all.isEmpty)
                const EmptyState(
                  icon: Icons.currency_exchange_rounded,
                  title: 'No refund requests',
                  subtitle:
                      'Customers can request refunds from Wallet → payment history. Requests will appear here.',
                )
              else if (filtered.isEmpty)
                const EmptyState(
                  icon: Icons.filter_alt_off_rounded,
                  title: 'No refunds in this filter',
                  subtitle: 'Try another status filter.',
                )
              else
                ...filtered.map(_refundCard),
            ],
          );
        },
      ),
    );
  }

  Widget _refundCard(Map<String, Object?> r) {
    final status = '${r['status']}';
    final pending = status == 'PENDING';
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Refund ${fmtMoney((r['amount'] as num?)?.toDouble() ?? 0)} (demo)',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 15.5,
                    ),
                  ),
                ),
                StatusBadge(status),
              ],
            ),
            const SizedBox(height: 6),
            DetailRow(
              label: 'Payment',
              value: '${r['payment_id'] ?? '-'}',
              icon: Icons.payments_outlined,
            ),
            DetailRow(
              label: 'Reason',
              value: '${r['reason'] ?? '-'}',
              icon: Icons.notes_outlined,
            ),
            if ('${r['admin_note'] ?? ''}'.trim().isNotEmpty)
              DetailRow(
                label: 'Admin note',
                value: '${r['admin_note']}',
                icon: Icons.admin_panel_settings_outlined,
              ),
            Text(
              'Requested ${fmtDate('${r['created_at']}')}'
              '${'${r['updated_at'] ?? ''}'.isNotEmpty ? ' • Updated ${fmtDate('${r['updated_at']}')}' : ''}',
              style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
            ),
            if (pending) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => _processRefund(r, 'APPROVED'),
                    icon: const Icon(Icons.check_circle_outline_rounded,
                        size: 17),
                    label: const Text('Approve refund'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _processRefund(r, 'REJECTED'),
                    icon: const Icon(Icons.cancel_outlined, size: 16),
                    label: const Text('Reject'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _processRefund(Map<String, Object?> r, String status) async {
    final note = TextEditingController(
      text: status == 'APPROVED'
          ? 'Approved by admin (demo)'
          : 'Rejected by admin (demo)',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title:
            Text(status == 'APPROVED' ? 'Approve refund?' : 'Reject refund?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              status == 'APPROVED'
                  ? 'Approve ${fmtMoney((r['amount'] as num?)?.toDouble() ?? 0)} demo refund and notify the customer?'
                  : 'Reject this demo refund request and notify the customer?',
            ),
            const SizedBox(height: 10),
            TextField(
              controller: note,
              decoration: const InputDecoration(labelText: 'Note to customer'),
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
            child: Text(status == 'APPROVED' ? 'Approve' : 'Reject'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final err = await ref.read(dbProvider).updateRefundStatus(
          '${r['id']}',
          status,
          adminNote: note.text.trim(),
          adminUserId: ref.read(sessionProvider).userId,
        );
    if (!mounted) return;
    showServiaSnack(
      context,
      err ?? 'Refund marked $status (demo).',
      error: err != null,
    );
    setState(() {});
  }

  // -------------------------------------------------------------------------
  // SUPPORT
  // -------------------------------------------------------------------------

  Widget _supportPage() {
    return const Padding(
      padding: EdgeInsets.fromLTRB(8, 10, 8, 0),
      child: SupportPanel(role: 'admin', allTickets: true),
    );
  }

  // -------------------------------------------------------------------------
  // SAFETY & LOGS
  // -------------------------------------------------------------------------

  Widget _safetyLogsPage() {
    final db = ref.read(dbProvider);
    return FutureBuilder<List<List<Map<String, Object?>>>>(
      future: Future.wait([
        db.getSosReports(),
        db.getAuditLogs(limit: 150),
        db.getLoginHistory(limit: 80),
      ]),
      builder: (context, snap) {
        final data = snap.data;
        final sos = data?[0] ?? const <Map<String, Object?>>[];
        final logs = data?[1] ?? const <Map<String, Object?>>[];
        final logins = data?[2] ?? const <Map<String, Object?>>[];
        final openSos = sos.where((s) => '${s['status']}' == 'OPEN').length;
        final failedLogins = logins.where((l) => l['success'] != 1).length;
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
          children: [
            PageHeader(
              title: 'Safety & logs',
              subtitle:
                  'SOS reports, audit trail and login history stored on this device.',
              icon: Icons.security_rounded,
              actions: [
                _notificationsButton(),
                IconButton.filledTonal(
                  tooltip: 'Refresh logs',
                  onPressed: () => setState(() {}),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ResponsiveGrid(
              minItemWidth: 150,
              spacing: 10,
              runSpacing: 10,
              children: [
                StatCard(
                  label: 'SOS reports',
                  value: '${sos.length}',
                  icon: Icons.sos_rounded,
                  color: ServiaTheme.danger,
                  caption: openSos > 0 ? '$openSos OPEN' : null,
                ),
                StatCard(
                  label: 'Audit events',
                  value: '${logs.length}',
                  icon: Icons.fact_check_outlined,
                  color: ServiaTheme.info,
                ),
                StatCard(
                  label: 'Login attempts',
                  value: '${logins.length}',
                  icon: Icons.login_rounded,
                  color: ServiaTheme.warning,
                  caption: failedLogins > 0 ? '$failedLogins FAILED' : null,
                ),
              ],
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoicePill(
                    label: 'SOS reports (${sos.length})',
                    icon: Icons.sos_rounded,
                    selected: _logsTab == 'SOS',
                    onTap: () => setState(() => _logsTab = 'SOS'),
                  ),
                  const SizedBox(width: 8),
                  ChoicePill(
                    label: 'Audit logs (${logs.length})',
                    icon: Icons.fact_check_outlined,
                    selected: _logsTab == 'AUDIT',
                    onTap: () => setState(() => _logsTab = 'AUDIT'),
                  ),
                  const SizedBox(width: 8),
                  ChoicePill(
                    label: 'Login history (${logins.length})',
                    icon: Icons.login_rounded,
                    selected: _logsTab == 'LOGIN',
                    onTap: () => setState(() => _logsTab = 'LOGIN'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (snap.connectionState == ConnectionState.waiting)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_logsTab == 'SOS')
              ..._sosList(sos)
            else if (_logsTab == 'AUDIT')
              ..._auditList(logs)
            else
              ..._loginList(logins),
          ],
        );
      },
    );
  }

  List<Widget> _sosList(List<Map<String, Object?>> sos) {
    if (sos.isEmpty) {
      return const [
        EmptyState(
          icon: Icons.sos_outlined,
          title: 'No SOS reports',
          subtitle:
              'Safety reports raised by customers from their Profile → Safety / SOS option will appear here.',
        ),
      ];
    }
    final scheme = Theme.of(context).colorScheme;
    return sos.map((s) {
      final status = '${s['status'] ?? 'OPEN'}';
      final resolved = status == 'RESOLVED' || status == 'CLOSED';
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SoftCard(
          padding: const EdgeInsets.all(13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: ServiaTheme.danger.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.sos_rounded,
                  color: ServiaTheme.danger,
                  size: 19,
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
                            '${s['type'] ?? 'Safety'} report',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        StatusBadge(status),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${s['description'] ?? ''}',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'User #${s['user_id'] ?? '-'} • ${fmtDate('${s['created_at']}')}',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (!resolved)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () async {
                            await ref
                                .read(dbProvider)
                                .updateSosStatus('${s['id']}', 'RESOLVED');
                            if (!mounted) return;
                            showServiaSnack(context, 'SOS report resolved.');
                            setState(() {});
                          },
                          icon: const Icon(Icons.check_circle_outline_rounded,
                              size: 16),
                          label: const Text('Mark resolved'),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }).toList();
  }

  List<Widget> _auditList(List<Map<String, Object?>> logs) {
    if (logs.isEmpty) {
      return const [
        EmptyState(
          icon: Icons.fact_check_outlined,
          title: 'No audit events yet',
          subtitle:
              'Actions like logins, bookings, assignments, refunds and password resets are recorded here.',
        ),
      ];
    }
    final scheme = Theme.of(context).colorScheme;
    return logs
        .map(
          (l) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SoftCard(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.history_rounded,
                    color: ServiaTheme.info,
                    size: 19,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${l['action']}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          '${l['entity_type'] ?? ''}${l['entity_id'] != null ? ' • ${shortId('${l['entity_id']}')}' : ''}'
                          '${'${l['details'] ?? ''}'.trim().isNotEmpty ? ' — ${l['details']}' : ''}',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${fmtDate('${l['created_at']}')} • by ${l['actor_role'] ?? 'system'}${l['actor_user_id'] != null ? ' #${l['actor_user_id']}' : ''}',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        )
        .toList();
  }

  List<Widget> _loginList(List<Map<String, Object?>> logins) {
    if (logins.isEmpty) {
      return const [
        EmptyState(
          icon: Icons.login_rounded,
          title: 'No login history yet',
          subtitle: 'Successful and failed login attempts will appear here.',
        ),
      ];
    }
    final scheme = Theme.of(context).colorScheme;
    return logins.map((l) {
      final ok = l['success'] == 1;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SoftCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: (ok ? ServiaTheme.success : ServiaTheme.danger)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  ok ? Icons.login_rounded : Icons.gpp_bad_outlined,
                  color: ok ? ServiaTheme.success : ServiaTheme.danger,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${l['username'] ?? '-'} • ${l['role'] ?? 'unknown'}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      '${l['message'] ?? ''}',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    Text(
                      fmtDate('${l['created_at']}'),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              StatusBadge(
                ok ? 'SUCCESS' : 'FAILED',
                label: ok ? 'SUCCESS' : 'FAILED',
              ),
            ],
          ),
        ),
      );
    }).toList();
  }
}

// ---------------------------------------------------------------------------
// Dashboard revenue bars
// ---------------------------------------------------------------------------
