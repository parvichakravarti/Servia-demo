import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/local/servia_database.dart';
import '../../../../core/models/booking.dart';
import '../../../../core/providers/data_providers.dart';
import '../../../../core/providers/session_provider.dart';
import '../../../../core/theme/servia_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/pdf_service.dart';
import '../../../../core/widgets/growth_sheets.dart';
import '../../../../core/widgets/servia_ui.dart';
import '../../../../core/widgets/shared_sheets.dart';
part 'customer_sheets_part.dart';
part 'customer_growth_part.dart';

const _slots = [
  '09:00 AM - 10:00 AM',
  '10:00 AM - 11:00 AM',
  '11:00 AM - 12:00 PM',
  '02:00 PM - 03:00 PM',
  '04:00 PM - 05:00 PM',
  '05:00 PM - 06:00 PM',
];

const _bookingSteps = [
  'REQUESTED',
  'ASSIGNED',
  'ACCEPTED',
  'ARRIVED',
  'IN_PROGRESS',
  'COMPLETED',
];

const _customerDestinations = [
  PortalDestination('Home', Icons.home_rounded),
  PortalDestination('Services', Icons.grid_view_rounded),
  PortalDestination('Bookings', Icons.receipt_long_rounded),
  PortalDestination('Wallet', Icons.account_balance_wallet_rounded),
  PortalDestination('Profile', Icons.person_rounded),
];

class CustomerPortal extends ConsumerStatefulWidget {
  const CustomerPortal({super.key});

  @override
  ConsumerState<CustomerPortal> createState() => _CustomerPortalState();
}

class _CustomerPortalState extends ConsumerState<CustomerPortal> {
  int _index = 0;
  String _category = 'All Services';
  String _query = '';
  String _sort = 'Popular';
  bool _favOnly = false;
  String _bookingFilter = 'ALL';
  String _bookingQuery = '';
  Set<String> _favorites = {};
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _submitSearch() {
    setState(() {
      _query = _searchCtrl.text.trim();
      _category = 'All Services';
      _favOnly = false;
      _index = 1;
    });
  }

  Future<void> _loadFavorites() async {
    final uid = ref.read(sessionProvider).userId;
    if (uid == null) return;
    final list = await ref.read(dbProvider).getFavorites(uid);
    if (!mounted) return;
    setState(() {
      _favorites = list.map((e) => '${e['item_id']}').toSet();
    });
  }

  Future<void> _refreshAll() async {
    ref.invalidate(myBookingsProvider);
    ref.invalidate(notificationsProvider);
    ref.invalidate(servicesProvider);
    ref.invalidate(activeCategoriesProvider);
    if (mounted) setState(() {});
    await _loadFavorites();
  }

  void _goTo(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final Widget page;
    switch (_index) {
      case 0:
        page = _home();
        break;
      case 1:
        page = _servicesPage();
        break;
      case 2:
        page = _bookingsPage();
        break;
      case 3:
        page = _walletPage();
        break;
      default:
        page = _profilePage();
    }
    return PortalScaffold(
      roleLabel: 'Customer',
      userName: session.name,
      destinations: _customerDestinations,
      selectedIndex: _index,
      onSelected: _goTo,
      child: page,
    );
  }

  // -------------------------------------------------------------------------
  // HOME
  // -------------------------------------------------------------------------

  Future<Map<String, Object?>> _loadHomeExtras() async {
    final db = ref.read(dbProvider);
    final uid = ref.read(sessionProvider).userId!;
    final announcement = await db.getSetting('app_announcement');
    final wallet = await db.getDemoWalletBalance(uid);
    final points = await db.getLoyaltyPoints(uid);
    final memberships = await db.getMemberships(uid);
    final activeMembership =
        memberships.where((m) => '${m['status']}' == 'ACTIVE').toList();
    return {
      'announcement': announcement,
      'wallet': wallet,
      'points': points,
      'membership': activeMembership.isEmpty ? null : activeMembership.first,
    };
  }

  Widget _home() {
    final session = ref.watch(sessionProvider);
    final servicesAsync = ref.watch(
      servicesProvider((category: 'All Services', q: '', activeOnly: true)),
    );
    final catsAsync = ref.watch(activeCategoriesProvider);
    final bookingsAsync = ref.watch(myBookingsProvider);
    final notifsAsync = ref.watch(notificationsProvider);
    final firstName = session.name.trim().split(RegExp(r'\s+')).first;

    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
        children: [
          Row(
            children: [
              AvatarInitials(name: session.name, size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hello, $firstName 👋',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.3,
                      ),
                    ),
                    Text(
                      'What do you need help with today?',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              () {
                final notifsList = notifsAsync.valueOrNull ?? const [];
                final unread =
                    notifsList.where((n) => n['is_read'] != 1).length;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    IconButton.filledTonal(
                      tooltip: 'Notifications',
                      onPressed: () => showNotificationsSheet(context, ref),
                      icon: const Icon(Icons.notifications_rounded),
                    ),
                    if (unread > 0)
                      Positioned(
                        right: -2,
                        top: -2,
                        child: CountBadge(count: unread),
                      ),
                  ],
                );
              }(),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchCtrl,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _submitSearch(),
            decoration: InputDecoration(
              hintText: 'Search for AC service, plumber, cleaning...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: IconButton(
                tooltip: 'Search services',
                onPressed: _submitSearch,
                icon: const Icon(Icons.arrow_forward_rounded),
              ),
            ),
          ),
          const SizedBox(height: 14),
          FutureBuilder<Map<String, Object?>>(
            future: _loadHomeExtras(),
            builder: (context, snap) {
              final data = snap.data ?? {};
              final announcement = data['announcement']?.toString() ?? '';
              final membership =
                  (data['membership'] as Map?)?.cast<String, Object?>();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (announcement.trim().isNotEmpty) ...[
                    InfoBanner(
                      icon: Icons.campaign_rounded,
                      title: 'Announcement',
                      message: announcement.trim(),
                      color: ServiaTheme.info,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (membership != null) ...[
                    InfoBanner(
                      icon: Icons.workspace_premium_rounded,
                      title: '${membership['plan_name']} member',
                      message:
                          '${membership['benefits'] ?? 'Priority support and member benefits'} • Valid till ${fmtDateShort('${membership['expires_at']}')}',
                      color: ServiaTheme.warning,
                    ),
                    const SizedBox(height: 12),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: SoftCard(
                          padding: const EdgeInsets.all(13),
                          onTap: () => _goTo(3),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.account_balance_wallet_rounded,
                                color: ServiaTheme.orange,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      fmtMoney(
                                        (data['wallet'] as num?)?.toDouble() ??
                                            0,
                                      ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 17,
                                      ),
                                    ),
                                    Text(
                                      'Demo wallet',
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
                              const Icon(Icons.chevron_right, size: 18),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SoftCard(
                          padding: const EdgeInsets.all(13),
                          onTap: () => _showLoyalty(),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.stars_rounded,
                                color: ServiaTheme.warning,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${data['points'] ?? 0} pts',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 17,
                                      ),
                                    ),
                                    Text(
                                      'Loyalty & referrals',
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
                              const Icon(Icons.chevron_right, size: 18),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          GradientHero(
            eyebrow: 'Welcome offer',
            title: 'Flat ₹50 off your first booking',
            subtitle:
                'Use coupon WELCOME50 at checkout — applied instantly and stored in your local SQLite database.',
            icon: Icons.local_offer_rounded,
            actions: [
              HeroButton(
                label: 'Copy WELCOME50',
                icon: Icons.copy_rounded,
                onPressed: () async {
                  await Clipboard.setData(
                    const ClipboardData(text: 'WELCOME50'),
                  );
                  if (mounted) {
                    showServiaSnack(
                        context, 'Coupon code WELCOME50 copied to clipboard.');
                  }
                },
              ),
              HeroButton(
                label: 'Explore services',
                icon: Icons.arrow_forward_rounded,
                onPressed: () {
                  setState(() {
                    _category = 'All Services';
                    _query = '';
                    _index = 1;
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 18),
          const SectionHeader(
            title: 'Quick actions',
            icon: Icons.bolt_rounded,
          ),
          const SizedBox(height: 10),
          ResponsiveGrid(
            minItemWidth: 150,
            spacing: 10,
            runSpacing: 10,
            children: [
              _quickAction(
                icon: Icons.add_home_work_rounded,
                label: 'Book a service',
                caption: 'Browse & schedule',
                onTap: () => _goTo(1),
              ),
              _quickAction(
                icon: Icons.receipt_long_rounded,
                label: 'My bookings',
                caption: 'Track & manage',
                onTap: () => _goTo(2),
              ),
              _quickAction(
                icon: Icons.currency_rupee_rounded,
                label: 'Wallet & payments',
                caption: 'Demo money only',
                onTap: () => _goTo(3),
              ),
              _quickAction(
                icon: Icons.support_agent_rounded,
                label: 'Help & support',
                caption: 'Tickets & chat',
                onTap: () => showSupportSheet(
                  context,
                  role: 'customer',
                  userId: session.userId,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const SectionHeader(
            title: 'Active booking',
            icon: Icons.track_changes_rounded,
          ),
          const SizedBox(height: 10),
          bookingsAsync.when(
            loading: () => const SkeletonCard(height: 150),
            error: (e, _) => Text('Could not load bookings: $e'),
            data: (list) {
              final active = list
                  .where((b) => ![
                        'COMPLETED',
                        'CANCELLED',
                        'REJECTED',
                      ].contains('${b['status']}'))
                  .toList();
              if (active.isEmpty) {
                return EmptyState(
                  icon: Icons.event_available_rounded,
                  title: 'No active booking right now',
                  subtitle:
                      'Book a service and track the provider, status and start OTP here.',
                  actionLabel: 'Book a service',
                  onAction: () => _goTo(1),
                );
              }
              final b = active.first;
              final status = '${b['status']}';
              final step = _bookingSteps.indexOf(status);
              return SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${b['service_name']}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        StatusBadge(status),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Booking #${b['booking_number'] ?? shortId('${b['id']}')} • ${fmtDateShort('${b['scheduled_date']}')} • ${b['scheduled_slot']}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.engineering_outlined, size: 16),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${b['provider_name'] ?? 'Assigning a professional...'}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value:
                            step < 0 ? 0.15 : (step + 1) / _bookingSteps.length,
                        minHeight: 7,
                        backgroundColor:
                            Theme.of(context).colorScheme.surfaceContainerHigh,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            step < 0
                                ? 'Waiting for updates'
                                : 'Step ${step + 1} of ${_bookingSteps.length} • ${statusLabel(status)}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () =>
                              showTimelineSheet(context, b, showOtp: true),
                          icon: const Icon(Icons.timeline_rounded, size: 16),
                          label: const Text('Track booking'),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 18),
          SectionHeader(
            title: 'Categories',
            icon: Icons.category_rounded,
            actionLabel: 'All services',
            onAction: () {
              setState(() {
                _category = 'All Services';
                _index = 1;
              });
            },
          ),
          const SizedBox(height: 10),
          catsAsync.when(
            loading: () => const SizedBox(
              height: 104,
              child: SkeletonBox(height: 104, radius: 16),
            ),
            error: (e, _) => Text('Could not load categories: $e'),
            data: (cats) => SizedBox(
              height: 104,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: cats.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  final c = cats[i];
                  return SoftCard(
                    radius: 16,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    onTap: () {
                      setState(() {
                        _category = '${c['name']}';
                        _query = '';
                        _index = 1;
                      });
                    },
                    child: SizedBox(
                      width: 96,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: ServiaTheme.orangeSoftTint,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              categoryIconFor(
                                '${c['icon']} ${c['name']}',
                              ),
                              color: ServiaTheme.teal,
                              size: 22,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            '${c['name']}',
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 18),
          SectionHeader(
            title: 'Popular services',
            icon: Icons.local_fire_department_rounded,
            actionLabel: 'See all',
            onAction: () => _goTo(1),
          ),
          const SizedBox(height: 10),
          servicesAsync.when(
            loading: () => const SkeletonList(count: 2, itemHeight: 170),
            error: (e, _) => Text('Could not load services: $e'),
            data: (svcs) => ResponsiveGrid(
              minItemWidth: 270,
              children: svcs.take(4).map((s) => _serviceCard(s)).toList(),
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader(
            title: 'Upcoming bookings',
            icon: Icons.event_note_rounded,
          ),
          const SizedBox(height: 10),
          bookingsAsync.when(
            loading: () => const SkeletonCard(height: 132),
            error: (e, _) => Text('$e'),
            data: (list) {
              final upcoming = list
                  .where((b) => ![
                        'COMPLETED',
                        'CANCELLED',
                        'REJECTED',
                      ].contains('${b['status']}'))
                  .take(2)
                  .toList();
              if (upcoming.isEmpty) {
                return _empty(
                  'No upcoming bookings',
                  'Book a service to see it here.',
                );
              }
              return Column(
                children: upcoming
                    .map((b) => _bookingCard(b, reviewed: false))
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 18),
          SectionHeader(
            title: 'Notifications',
            icon: Icons.notifications_rounded,
            actionLabel: 'View all',
            onAction: () => showNotificationsSheet(context, ref),
          ),
          const SizedBox(height: 10),
          notifsAsync.when(
            loading: () => const SizedBox(),
            error: (e, _) => Text('$e'),
            data: (ns) {
              if (ns.isEmpty) {
                return _empty(
                  'No notifications',
                  'You are all caught up.',
                );
              }
              return Column(
                children: ns
                    .take(3)
                    .map(
                      (n) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: SoftCard(
                          padding: const EdgeInsets.all(12),
                          onTap: () async {
                            await ref
                                .read(dbProvider)
                                .markNotificationRead('${n['id']}');
                            ref.invalidate(notificationsProvider);
                            if (mounted) setState(() {});
                          },
                          child: Row(
                            children: [
                              Icon(
                                n['is_read'] == 1
                                    ? Icons.notifications_none_rounded
                                    : Icons.notifications_active_rounded,
                                color: n['is_read'] == 1
                                    ? Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant
                                    : ServiaTheme.orange,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${n['title']}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Text(
                                      '${n['body']}',
                                      maxLines: 2,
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
                            ],
                          ),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _quickAction({
    required IconData icon,
    required String label,
    required String caption,
    required VoidCallback onTap,
  }) {
    return SoftCard(
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: ServiaTheme.orangeSoftTint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: ServiaTheme.teal, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                Text(
                  caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty(String title, String subtitle) => EmptyState(
        title: title,
        subtitle: subtitle,
      );

  // -------------------------------------------------------------------------
  // SERVICE CARDS & DETAILS
  // -------------------------------------------------------------------------

  Widget _serviceCard(Map<String, Object?> s) {
    final id = '${s['id']}';
    final fav = _favorites.contains(id);
    final rating = (s['rating'] as num?)?.toDouble() ?? 4.5;
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: ServiaTheme.orangeSoftTint,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  categoryIconFor(
                      '${s['category_name']} ${s['category_icon'] ?? ''}'),
                  color: ServiaTheme.teal,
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
                    const SizedBox(height: 2),
                    Text(
                      '${s['category_name']} • ${s['duration_minutes']} mins',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: fav ? 'Remove from favourites' : 'Add to favourites',
                visualDensity: VisualDensity.compact,
                onPressed: () => _toggleFavorite(s),
                icon: Icon(
                  fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  color: fav
                      ? ServiaTheme.danger
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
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
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.star_rounded, color: Colors.amber, size: 18),
              const SizedBox(width: 3),
              Text(
                '${rating.toStringAsFixed(1)} (${s['review_count'] ?? 0})',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                fmtMoney((s['price'] as num?)?.toDouble() ?? 0),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: ServiaTheme.orange,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _showService(s),
                  child: const Text('Details'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => _openBookingSheet(s),
                  child: const Text('Book now'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _toggleFavorite(Map<String, Object?> s) async {
    final uid = ref.read(sessionProvider).userId!;
    final id = '${s['id']}';
    final wasFav = _favorites.contains(id);
    await ref.read(dbProvider).toggleFavorite(
          userId: uid,
          itemType: 'service',
          itemId: id,
          name: '${s['name']}',
        );
    ref.invalidate(favoritesProvider);
    await _loadFavorites();
    if (mounted) {
      showServiaSnack(
        context,
        wasFav
            ? 'Removed ${s['name']} from favourites.'
            : 'Added ${s['name']} to favourites.',
      );
    }
  }

  Future<void> _showService(Map<String, Object?> s) async {
    final uid = ref.read(sessionProvider).userId!;
    await ref.read(dbProvider).addRecentlyViewed(uid, '${s['id']}');
    if (!mounted) return;
    final fav = _favorites.contains('${s['id']}');
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.viewInsetsOf(ctx).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: ServiaTheme.orangeSoftTint,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      categoryIconFor(
                          '${s['category_name']} ${s['category_icon'] ?? ''}'),
                      color: ServiaTheme.teal,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${s['name']}',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${s['category_name']} • ${s['duration_minutes']} mins • Warranty: ${s['warranty'] ?? 'N/A'}',
                style: TextStyle(
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '${s['description']}',
                style: const TextStyle(height: 1.4),
              ),
              const SizedBox(height: 12),
              _inclusionBox(
                ctx,
                'Inclusions',
                '${s['inclusions'] ?? 'Not specified'}',
                Icons.check_circle_outline_rounded,
                ServiaTheme.success,
              ),
              const SizedBox(height: 8),
              _inclusionBox(
                ctx,
                'Exclusions',
                '${s['exclusions'] ?? 'Not specified'}',
                Icons.remove_circle_outline_rounded,
                ServiaTheme.danger,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Text(
                    fmtMoney((s['price'] as num?)?.toDouble() ?? 0),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: ServiaTheme.orange,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text('+ 18% tax (demo)'),
                  const Spacer(),
                  OutlinedButton.icon(
                    onPressed: fav
                        ? null
                        : () async {
                            Navigator.pop(ctx);
                            await _toggleFavorite(s);
                          },
                    icon: Icon(
                      fav
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 18,
                    ),
                    label: Text(fav ? 'Favourited' : 'Favourite'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _openBookingSheet(s);
                  },
                  icon: const Icon(Icons.event_available_rounded),
                  label: const Text('Book this service'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _inclusionBox(
    BuildContext ctx,
    String title,
    String text,
    IconData icon,
    Color color,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.w800, color: color),
                ),
                const SizedBox(height: 2),
                Text(text, style: const TextStyle(fontSize: 12.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openBookingSheet(Map<String, Object?> s) async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: _BookingSheet(service: s),
      ),
    );
    if (created == true && mounted) {
      ref.invalidate(myBookingsProvider);
      ref.invalidate(notificationsProvider);
      if (mounted) {
        setState(() => _index = 2);
      }
    }
  }

  // -------------------------------------------------------------------------
  // SERVICES PAGE
  // -------------------------------------------------------------------------

  Widget _servicesPage() {
    final catsAsync = ref.watch(activeCategoriesProvider);
    final servicesAsync = ref.watch(
      servicesProvider((category: _category, q: _query, activeOnly: true)),
    );
    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
        children: [
          PageHeader(
            title: 'Services',
            subtitle:
                'Browse verified home services and book a slot in seconds.',
            icon: Icons.grid_view_rounded,
            actions: [
              if (_favOnly)
                OutlinedButton.icon(
                  onPressed: () => setState(() => _favOnly = false),
                  icon: const Icon(Icons.close, size: 16),
                  label: const Text('Clear favourites filter'),
                ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded),
              hintText: 'Search for AC, cleaning, electrician...',
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                    ),
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 10),
          catsAsync.when(
            loading: () => const SizedBox(),
            error: (e, _) => Text('$e'),
            data: (cats) {
              final names = [
                'All Services',
                ...cats.map((c) => '${c['name']}')
              ];
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final n in names)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoicePill(
                          label: n,
                          icon: n == 'All Services'
                              ? Icons.apps_rounded
                              : categoryIconFor(n),
                          selected: _category == n,
                          onTap: () => setState(() => _category = n),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final sort in const [
                  'Popular',
                  'Price: low to high',
                  'Price: high to low',
                  'Top rated',
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoicePill(
                      label: sort,
                      icon: Icons.sort_rounded,
                      selected: _sort == sort,
                      onTap: () => setState(() => _sort = sort),
                    ),
                  ),
                ChoicePill(
                  label: 'Favourites only (${_favorites.length})',
                  icon: Icons.favorite_rounded,
                  selected: _favOnly,
                  onTap: () => setState(() => _favOnly = !_favOnly),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          servicesAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(12),
              child: SkeletonList(count: 2, itemHeight: 150),
            ),
            error: (e, _) => EmptyState(
              icon: Icons.error_outline_rounded,
              title: 'Could not load services',
              subtitle: '$e',
            ),
            data: (list) {
              var items = List<Map<String, Object?>>.from(list);
              if (_favOnly) {
                items = items
                    .where((s) => _favorites.contains('${s['id']}'))
                    .toList();
              }
              switch (_sort) {
                case 'Price: low to high':
                  items.sort(
                    (a, b) => ((a['price'] as num?)?.toDouble() ?? 0)
                        .compareTo((b['price'] as num?)?.toDouble() ?? 0),
                  );
                  break;
                case 'Price: high to low':
                  items.sort(
                    (a, b) => ((b['price'] as num?)?.toDouble() ?? 0)
                        .compareTo((a['price'] as num?)?.toDouble() ?? 0),
                  );
                  break;
                case 'Top rated':
                  items.sort(
                    (a, b) => ((b['rating'] as num?)?.toDouble() ?? 0)
                        .compareTo((a['rating'] as num?)?.toDouble() ?? 0),
                  );
                  break;
                default:
                  break;
              }
              if (items.isEmpty) {
                return EmptyState(
                  icon: Icons.search_off_rounded,
                  title: _favOnly
                      ? 'No favourite services yet'
                      : 'No services found',
                  subtitle: _favOnly
                      ? 'Tap the heart icon on a service to add it here.'
                      : 'Try a different category, search term or clear filters.',
                  actionLabel: 'Reset filters',
                  onAction: () {
                    _searchCtrl.clear();
                    setState(() {
                      _category = 'All Services';
                      _query = '';
                      _favOnly = false;
                      _sort = 'Popular';
                    });
                  },
                );
              }
              return ResponsiveGrid(
                minItemWidth: 270,
                children: items.map(_serviceCard).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // BOOKINGS PAGE
  // -------------------------------------------------------------------------

  Future<Map<String, Object?>> _loadBookingsData() async {
    final db = ref.read(dbProvider);
    final uid = ref.read(sessionProvider).userId!;
    // Materialise any recurring/AMC visits that are due so they show up as
    // real bookings automatically when the customer opens My bookings.
    await db.generateDueRecurringBookings(customerUserId: uid);
    final bookings = await db.getBookings(customerUserId: uid);
    final reviews = await db.getReviews(customerUserId: uid);
    final quotes = await db.getQuotesForCustomer(uid);
    final disputes = await db.getDisputes(customerUserId: uid);
    return {
      'bookings': bookings,
      'reviews': reviews,
      'quotes': quotes,
      'disputes': disputes,
    };
  }

  Widget _bookingsPage() {
    return FutureBuilder<Map<String, Object?>>(
      future: _loadBookingsData(),
      builder: (context, snap) {
        final data = snap.data ?? {};
        final bookings =
            (data['bookings'] as List?)?.cast<Map<String, Object?>>() ??
                const <Map<String, Object?>>[];
        final reviews =
            (data['reviews'] as List?)?.cast<Map<String, Object?>>() ??
                const <Map<String, Object?>>[];
        final reviewedIds = reviews.map((r) => '${r['booking_id']}').toSet();
        final quotes =
            (data['quotes'] as List?)?.cast<Map<String, Object?>>() ??
                const <Map<String, Object?>>[];
        final disputes =
            (data['disputes'] as List?)?.cast<Map<String, Object?>>() ??
                const <Map<String, Object?>>[];
        final pendingQuotes =
            quotes.where((x) => '${x['status']}' == 'PENDING').toList();
        final q = _bookingQuery.trim().toLowerCase();
        final filtered = bookings.where((b) {
          final status = '${b['status']}';
          final matchesFilter = switch (_bookingFilter) {
            'ACTIVE' =>
              !['COMPLETED', 'CANCELLED', 'REJECTED'].contains(status),
            'COMPLETED' => status == 'COMPLETED',
            'CANCELLED' => ['CANCELLED', 'REJECTED'].contains(status),
            _ => true,
          };
          if (!matchesFilter) return false;
          if (q.isEmpty) return true;
          return '${b['service_name']} ${b['booking_number'] ?? ''} ${b['provider_name'] ?? ''}'
              .toLowerCase()
              .contains(q);
        }).toList();
        final activeCount = bookings
            .where((b) => !['COMPLETED', 'CANCELLED', 'REJECTED']
                .contains('${b['status']}'))
            .length;
        final completedCount =
            bookings.where((b) => '${b['status']}' == 'COMPLETED').length;
        final cancelledCount = bookings
            .where((b) => ['CANCELLED', 'REJECTED'].contains('${b['status']}'))
            .length;
        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(myBookingsProvider);
            if (mounted) setState(() {});
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
            children: [
              PageHeader(
                title: 'My bookings',
                subtitle:
                    'Track service status, chat with your provider and manage payments.',
                icon: Icons.receipt_long_rounded,
                actions: [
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
                  hintText: 'Search bookings by service or booking number',
                ),
                onChanged: (v) => setState(() => _bookingQuery = v),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoicePill(
                      label: 'All (${bookings.length})',
                      selected: _bookingFilter == 'ALL',
                      onTap: () => setState(() => _bookingFilter = 'ALL'),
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
              if (pendingQuotes.isNotEmpty) ...[
                InfoBanner(
                  icon: Icons.request_quote_outlined,
                  title:
                      '${pendingQuotes.length} quote${pendingQuotes.length == 1 ? '' : 's'} waiting for your approval',
                  message:
                      'Open the booking below and tap Quotes to review extra work or parts before the provider proceeds.',
                  color: ServiaTheme.coralDeep,
                ),
                const SizedBox(height: 12),
              ],
              if (snap.connectionState == ConnectionState.waiting)
                const Padding(
                  padding: EdgeInsets.all(30),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (bookings.isEmpty)
                EmptyState(
                  icon: Icons.event_note_rounded,
                  title: 'No bookings yet',
                  subtitle:
                      'Book your first home service and it will show up here with live status updates.',
                  actionLabel: 'Browse services',
                  onAction: () => _goTo(1),
                )
              else if (filtered.isEmpty)
                const EmptyState(
                  icon: Icons.filter_alt_off_rounded,
                  title: 'No matching bookings',
                  subtitle: 'Try another filter or search term.',
                )
              else
                ...filtered.map(
                  (b) {
                    final bookingId = '${b['id']}';
                    final bookingQuotes = quotes
                        .where((x) => '${x['booking_id']}' == bookingId)
                        .toList();
                    Map<String, Object?>? dispute;
                    for (final d in disputes) {
                      if ('${d['booking_id']}' == bookingId) {
                        dispute = d;
                        break;
                      }
                    }
                    return _bookingCard(
                      b,
                      reviewed: reviewedIds.contains(bookingId),
                      quotes: bookingQuotes,
                      dispute: dispute,
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _bookingCard(
    Map<String, Object?> b, {
    required bool reviewed,
    List<Map<String, Object?>> quotes = const [],
    Map<String, Object?>? dispute,
  }) {
    final status = '${b['status']}';
    final active = !['COMPLETED', 'CANCELLED', 'REJECTED'].contains(status);
    final hasProvider = (b['provider_user_id'] as num?) != null;
    final pendingQuoteCount =
        quotes.where((x) => '${x['status']}' == 'PENDING').length;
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
                    '${b['service_name']}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(status),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Booking #${b['booking_number'] ?? shortId('${b['id']}')} • ${fmtDateShort('${b['scheduled_date']}')} • ${b['scheduled_slot']}',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 3),
            Row(
              children: [
                const Icon(Icons.location_on_outlined, size: 15),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    '${b['address_text']}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            Row(
              children: [
                const Icon(Icons.engineering_outlined, size: 15),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    '${b['provider_name'] ?? 'Assigning a professional...'}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  fmtMoney((b['total_amount'] as num?)?.toDouble() ?? 0),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                    color: ServiaTheme.orange,
                  ),
                ),
                StatusBadge(
                  '${b['payment_status'] ?? 'PENDING'}',
                  label:
                      '${b['payment_status'] ?? 'PENDING'} • ${b['payment_method'] ?? '-'}',
                ),
                if (reviewed) const StatusBadge('REVIEWED', label: 'REVIEWED'),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: () => showTimelineSheet(context, b, showOtp: true),
                  icon: const Icon(Icons.timeline_rounded, size: 16),
                  label: const Text('Details'),
                ),
                if (hasProvider && status != 'CANCELLED')
                  OutlinedButton.icon(
                    onPressed: () =>
                        showChatSheet(context, booking: b, asCustomer: true),
                    icon:
                        const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                    label: const Text('Chat'),
                  ),
                if (active)
                  OutlinedButton.icon(
                    onPressed: () => _cancelBooking(b),
                    icon: const Icon(Icons.cancel_outlined, size: 16),
                    label: const Text('Cancel'),
                  ),
                if (active)
                  OutlinedButton.icon(
                    onPressed: () => _rescheduleBooking(b),
                    icon: const Icon(Icons.edit_calendar_outlined, size: 16),
                    label: const Text('Reschedule'),
                  ),
                if (hasProvider && status != 'CANCELLED')
                  OutlinedButton.icon(
                    onPressed: () => showBookingQuotesSheet(
                      context,
                      ref,
                      booking: b,
                      asProvider: false,
                      onChanged: () => setState(() {}),
                    ),
                    icon: const Icon(Icons.request_quote_outlined, size: 16),
                    label: Text(
                      pendingQuoteCount > 0
                          ? 'Quotes ($pendingQuoteCount pending)'
                          : 'Quotes',
                    ),
                  ),
                if (dispute != null)
                  OutlinedButton.icon(
                    onPressed: () async {
                      await showDisputeRoomSheet(
                        context,
                        ref,
                        disputeId: '${dispute['id']}',
                        role: 'customer',
                        onChanged: () => setState(() {}),
                      );
                      if (mounted) setState(() {});
                    },
                    icon: const Icon(Icons.gavel_rounded, size: 16),
                    label: const Text('View dispute'),
                  )
                else if (status == 'COMPLETED')
                  OutlinedButton.icon(
                    onPressed: () async {
                      await showRaiseDisputeSheet(
                        context,
                        ref,
                        booking: b,
                        onChanged: () => setState(() {}),
                      );
                      if (mounted) setState(() {});
                    },
                    icon: const Icon(Icons.report_problem_outlined, size: 16),
                    label: const Text('Raise dispute'),
                  ),
                if (status == 'COMPLETED')
                  OutlinedButton.icon(
                    onPressed: reviewed ? null : () => _reviewBooking(b),
                    icon: const Icon(Icons.star_outline_rounded, size: 16),
                    label: Text(reviewed ? 'Reviewed' : 'Rate service'),
                  ),
                OutlinedButton.icon(
                  onPressed: () => _downloadInvoice(b),
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                  label: const Text('Invoice PDF'),
                ),
                if (status == 'COMPLETED')
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        _category = 'All Services';
                        _query = '${b['service_name']}';
                        _index = 1;
                      });
                    },
                    icon: const Icon(Icons.replay_rounded, size: 16),
                    label: const Text('Book again'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _cancelBooking(Map<String, Object?> b) async {
    final reasonCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel booking?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Booking #${b['booking_number']} for ${b['service_name']} will be cancelled. Demo payments are not reversed automatically — you can request a refund from the Wallet tab if you paid online.',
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
              ? 'Cancelled by customer'
              : reasonCtrl.text.trim(),
          actorRole: 'customer',
          actorUserId: ref.read(sessionProvider).userId,
        );
    if (!mounted) return;
    showServiaSnack(context, err ?? 'Booking cancelled.', error: err != null);
    ref.invalidate(myBookingsProvider);
    setState(() {});
  }

  Future<void> _rescheduleBooking(Map<String, Object?> b) async {
    DateTime date = DateTime.now().add(const Duration(days: 1));
    String slot = '${b['scheduled_slot']}';
    if (!_slots.contains(slot)) slot = _slots.first;
    final count = (b['reschedule_count'] as num?)?.toInt() ?? 0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Reschedule booking'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reschedules used: $count of 2',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final p = await showDatePicker(
                      context: ctx,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 60)),
                      initialDate: date,
                    );
                    if (p != null) setD(() => date = p);
                  },
                  icon: const Icon(Icons.calendar_today_rounded, size: 16),
                  label: Text(fmtDateShort(date.toIso8601String())),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final s in _slots)
                      ChoicePill(
                        label: s,
                        selected: slot == s,
                        onTap: () => setD(() => slot = s),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Back'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save new slot'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final err = await ref.read(dbProvider).rescheduleBooking(
          bookingId: '${b['id']}',
          newDate: fmtDateShort(date.toIso8601String()),
          newSlot: slot,
          actorRole: 'customer',
          actorUserId: ref.read(sessionProvider).userId,
        );
    if (!mounted) return;
    showServiaSnack(
      context,
      err ??
          'Booking rescheduled to ${fmtDateShort(date.toIso8601String())}, $slot.',
      error: err != null,
    );
    ref.invalidate(myBookingsProvider);
    setState(() {});
  }

  Future<void> _reviewBooking(Map<String, Object?> b) async {
    int rating = 5;
    final comment = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Rate your service'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${b['service_name']} • ${b['provider_name'] ?? 'Provider'}',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  5,
                  (i) => IconButton(
                    tooltip: '${i + 1} star',
                    onPressed: () => setD(() => rating = i + 1),
                    icon: Icon(
                      i < rating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: Colors.amber,
                      size: 30,
                    ),
                  ),
                ),
              ),
              TextField(
                controller: comment,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Comment (optional)',
                ),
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
              child: const Text('Submit review'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(dbProvider).createReview(
            id: ref.read(dbProvider).newId(),
            bookingId: '${b['id']}',
            rating: rating,
            comment: comment.text.trim(),
            customerUserId: ref.read(sessionProvider).userId,
            providerUserId: (b['provider_user_id'] as num?)?.toInt(),
          );
      if (!mounted) return;
      showServiaSnack(context, 'Thanks! Your review was saved.');
    } catch (e) {
      if (!mounted) return;
      showServiaSnack(
        context,
        'You have already reviewed this booking.',
        error: true,
      );
    }
    ref.invalidate(myBookingsProvider);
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
  // WALLET PAGE
  // -------------------------------------------------------------------------

  Future<Map<String, Object?>> _loadWalletData() async {
    final db = ref.read(dbProvider);
    final uid = ref.read(sessionProvider).userId!;
    final balance = await db.getDemoWalletBalance(uid);
    final payments = await db.paymentHistory(userId: uid);
    final refunds = await db.getCustomerRefunds(uid);
    return {'balance': balance, 'payments': payments, 'refunds': refunds};
  }

  Widget _walletPage() {
    return RefreshIndicator(
      onRefresh: () async => setState(() {}),
      child: FutureBuilder<Map<String, Object?>>(
        future: _loadWalletData(),
        builder: (context, snap) {
          final data = snap.data ?? {};
          final balance = (data['balance'] as num?)?.toDouble() ?? 0;
          final payments =
              (data['payments'] as List?)?.cast<Map<String, Object?>>() ??
                  const <Map<String, Object?>>[];
          final refunds =
              (data['refunds'] as List?)?.cast<Map<String, Object?>>() ??
                  const <Map<String, Object?>>[];
          final refundedPaymentIds = refunds
              .where((r) => ['PENDING', 'APPROVED'].contains('${r['status']}'))
              .map((r) => '${r['payment_id']}')
              .toSet();
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
            children: [
              PageHeader(
                title: 'Wallet & payments',
                subtitle:
                    'Simulated wallet, demo payments and refund requests — all stored locally.',
                icon: Icons.account_balance_wallet_rounded,
                actions: [
                  IconButton.filledTonal(
                    tooltip: 'Refresh wallet',
                    onPressed: () => setState(() {}),
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              GradientHero(
                eyebrow: 'Demo wallet balance',
                title: fmtMoney(balance),
                subtitle:
                    'Local-only demo money. Top-ups and booking payments are simulated; no real funds move.',
                icon: Icons.account_balance_wallet_rounded,
                colors: const [
                  Color(0xFF1E3A8A),
                  Color(0xFF2563EB),
                  Color(0xFF60A5FA),
                ],
                actions: [
                  for (final amount in const [100, 199, 500])
                    HeroButton(
                      label: '+ ₹$amount',
                      icon: Icons.add_rounded,
                      onPressed: () => _topUpWallet(amount.toDouble()),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              InfoBanner(
                icon: Icons.info_outline_rounded,
                title: 'Demo payment system',
                message:
                    'UPI, Card, Wallet and Cash options are simulated. Successful payments can be refunded with a request that an admin approves or rejects in the Admin portal.',
                actionLabel: 'Download statement PDF',
                onAction: () => _downloadWalletStatement(payments, refunds),
              ),
              const SizedBox(height: 18),
              SectionHeader(
                title: 'Refund requests (${refunds.length})',
                icon: Icons.undo_rounded,
              ),
              const SizedBox(height: 8),
              if (refunds.isEmpty)
                const EmptyState(
                  icon: Icons.currency_exchange_rounded,
                  title: 'No refund requests',
                  subtitle:
                      'Request a refund from an eligible payment below and track its status here.',
                )
              else
                ...refunds.map(
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SoftCard(
                      padding: const EdgeInsets.all(13),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${r['service_name'] ?? 'Demo payment'} • ${fmtMoney((r['amount'] as num?)?.toDouble() ?? 0)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              StatusBadge('${r['status']}'),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Reason: ${r['reason']}',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                          if ('${r['admin_note'] ?? ''}'.isNotEmpty)
                            Text(
                              'Admin note: ${r['admin_note']}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          const SizedBox(height: 2),
                          Text(
                            'Requested ${fmtDate('${r['created_at']}')}',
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
              const SizedBox(height: 18),
              SectionHeader(
                title: 'Payment history (${payments.length})',
                icon: Icons.receipt_long_rounded,
              ),
              const SizedBox(height: 8),
              if (snap.connectionState == ConnectionState.waiting)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (payments.isEmpty)
                const EmptyState(
                  icon: Icons.payments_outlined,
                  title: 'No payments yet',
                  subtitle:
                      'Wallet top-ups and booking payments will appear here.',
                )
              else
                ...payments.map(
                  (p) => _paymentCard(p, refundedPaymentIds),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _paymentCard(Map<String, Object?> p, Set<String> refundedPaymentIds) {
    final success = '${p['status']}' == 'SUCCESS';
    final paymentId = '${p['id']}';
    final isTopUp = '${p['booking_id'] ?? ''}'.startsWith('wallet:');
    final canRefund =
        success && !isTopUp && !refundedPaymentIds.contains(paymentId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SoftCard(
        padding: const EdgeInsets.all(13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: (success ? ServiaTheme.success : ServiaTheme.danger)
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                success
                    ? Icons.check_circle_outline_rounded
                    : Icons.error_outline_rounded,
                color: success ? ServiaTheme.success : ServiaTheme.danger,
                size: 20,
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
                          '${p['method']} • ${fmtMoney((p['amount'] as num?)?.toDouble() ?? 0)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      StatusBadge(
                        '${p['status']}',
                        label: isTopUp ? 'TOP-UP' : '${p['status']}',
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Ref: ${p['reference']}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    '${fmtDate('${p['created_at']}')} • ${p['note'] ?? ''}',
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (canRefund)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => _requestRefund(p),
                        icon: const Icon(Icons.undo_rounded, size: 16),
                        label: const Text('Request refund'),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _topUpWallet(double amount) async {
    final ok = await _simulatePayment(
      context,
      amount,
      'Demo Wallet',
      'Add ${fmtMoney(amount)} to your demo wallet.',
    );
    if (ok != true) {
      if (mounted) {
        showServiaSnack(context, 'Top-up cancelled (demo).', error: true);
      }
      return;
    }
    final uid = ref.read(sessionProvider).userId!;
    final refNo =
        await ref.read(dbProvider).topUpDemoWallet(userId: uid, amount: amount);
    if (!mounted) return;
    showServiaSnack(
        context, 'Wallet topped up by ${fmtMoney(amount)} (demo). Ref: $refNo');
    setState(() {});
  }

  Future<void> _requestRefund(Map<String, Object?> p) async {
    final reasonCtrl = TextEditingController(text: 'Customer requested refund');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Request refund (demo)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Refund ${fmtMoney((p['amount'] as num?)?.toDouble() ?? 0)} for ${p['method']} payment ${p['reference']}?',
            ),
            const SizedBox(height: 6),
            const Text(
              'An administrator will approve or reject the request in the Admin portal.',
              style: TextStyle(fontSize: 12),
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
            child: const Text('Back'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Submit request'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final err = await ref.read(dbProvider).requestRefund(
          paymentId: '${p['id']}',
          amount: (p['amount'] as num?)?.toDouble() ?? 0,
          reason: reasonCtrl.text.trim().isEmpty
              ? 'Customer requested refund'
              : reasonCtrl.text.trim(),
        );
    if (!mounted) return;
    showServiaSnack(context, err ?? 'Refund request submitted (demo).',
        error: err != null);
    setState(() {});
  }

  Future<void> _downloadWalletStatement(
    List<Map<String, Object?>> payments,
    List<Map<String, Object?>> refunds,
  ) async {
    try {
      final rows = <List<String>>[
        for (final p in payments)
          [
            fmtDateShort('${p['created_at']}'),
            'PAYMENT',
            '${p['method']}',
            fmtMoney((p['amount'] as num?)?.toDouble() ?? 0),
            '${p['status']}',
            '${p['reference']}',
          ],
        for (final r in refunds)
          [
            fmtDateShort('${r['created_at']}'),
            'REFUND',
            '${r['payment_method'] ?? 'Refund'}',
            fmtMoney((r['amount'] as num?)?.toDouble() ?? 0),
            '${r['status']}',
            '${r['payment_reference'] ?? r['payment_id']}',
          ],
      ];
      final doc = await PdfService.simpleReport(
        'Servia Demo Wallet Statement',
        ['Date', 'Type', 'Method', 'Amount', 'Status', 'Reference'],
        rows.isEmpty
            ? [
                ['-', '-', '-', '0', '-', 'No transactions yet'],
              ]
            : rows,
        note:
            'DEMO statement generated locally from SQLite. No real money was charged or transferred.',
      );
      await PdfService.sharePdf('servia-wallet-statement.pdf', doc);
    } catch (e) {
      if (mounted) {
        showServiaSnack(context, 'Could not create statement PDF: $e',
            error: true);
      }
    }
  }

  // -------------------------------------------------------------------------
  // PROFILE PAGE
  // -------------------------------------------------------------------------

  Future<Map<String, Object?>> _loadProfileData() async {
    final db = ref.read(dbProvider);
    final uid = ref.read(sessionProvider).userId!;
    final membership = await db.getMemberships(uid);
    final amc = await db.getAmcSubscriptions(uid);
    final points = await db.getLoyaltyPoints(uid);
    final referrals = await db.getReferrals(uid);
    final bookings = await db.getBookings(customerUserId: uid);
    final favorites = await db.getFavorites(uid);
    final plans = await db.getRecurringPlans(uid);
    final disputes = await db.getDisputes(customerUserId: uid);
    return {
      'memberships': membership,
      'amc': amc,
      'points': points,
      'referrals': referrals,
      'bookings': bookings.length,
      'favorites': favorites.length,
      'plans': plans,
      'disputes': disputes,
    };
  }

  Widget _profilePage() {
    final session = ref.watch(sessionProvider);
    return RefreshIndicator(
      onRefresh: () async => setState(() {}),
      child: FutureBuilder<Map<String, Object?>>(
        future: _loadProfileData(),
        builder: (context, snap) {
          final data = snap.data ?? {};
          final memberships =
              (data['memberships'] as List?)?.cast<Map<String, Object?>>() ??
                  const <Map<String, Object?>>[];
          final amcs = (data['amc'] as List?)?.cast<Map<String, Object?>>() ??
              const <Map<String, Object?>>[];
          final activeMembership =
              memberships.where((m) => '${m['status']}' == 'ACTIVE').toList();
          final points = (data['points'] as num?)?.toInt() ?? 0;
          final plans =
              (data['plans'] as List?)?.cast<Map<String, Object?>>() ??
                  const <Map<String, Object?>>[];
          final activePlans =
              plans.where((p) => '${p['status']}' == 'ACTIVE').length;
          final disputes =
              (data['disputes'] as List?)?.cast<Map<String, Object?>>() ??
                  const <Map<String, Object?>>[];
          final openDisputes = disputes
              .where((d) => ['OPEN', 'UNDER_REVIEW'].contains('${d['status']}'))
              .length;
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
            children: [
              const PageHeader(
                title: 'Profile & settings',
                subtitle: 'Account, addresses, rewards, support and safety.',
                icon: Icons.person_rounded,
              ),
              const SizedBox(height: 14),
              SoftCard(
                padding: const EdgeInsets.all(16),
                child: Row(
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
                          const StatusBadge('CUSTOMER', label: 'CUSTOMER'),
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
                    label: 'Total bookings',
                    value: '${data['bookings'] ?? 0}',
                    color: ServiaTheme.info,
                  ),
                  MiniSummary(
                    label: 'Loyalty points',
                    value: '$points',
                    color: ServiaTheme.warning,
                  ),
                  MiniSummary(
                    label: 'Favourites',
                    value: '${data['favorites'] ?? 0}',
                    color: ServiaTheme.danger,
                  ),
                  MiniSummary(
                    label: 'Active membership',
                    value: activeMembership.isEmpty
                        ? 'None'
                        : '${activeMembership.first['plan_name']}',
                    color: ServiaTheme.success,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              InfoBanner(
                icon: Icons.workspace_premium_rounded,
                title: activeMembership.isNotEmpty
                    ? '${activeMembership.first['plan_name']} is active'
                    : 'Membership & AMC plans',
                message: activeMembership.isNotEmpty
                    ? '${activeMembership.first['benefits'] ?? 'Priority support and extra discounts'} • ${amcs.length} AMC subscription(s)'
                    : 'Unlock priority support and member perks with Servia Plus, or subscribe to an annual AMC plan for regular home care.',
                color: ServiaTheme.warning,
                actionLabel: 'View plans',
                onAction: _showMembership,
              ),
              const SizedBox(height: 18),
              const SectionHeader(title: 'Account', icon: Icons.badge_rounded),
              const SizedBox(height: 8),
              _profileAction(
                Icons.edit_rounded,
                'Edit profile',
                'Name, email and phone',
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
                Icons.location_on_outlined,
                'Saved addresses',
                'Manage service addresses',
                _manageAddresses,
              ),
              const SizedBox(height: 12),
              const SectionHeader(
                title: 'Rewards & plans',
                icon: Icons.card_giftcard_rounded,
              ),
              const SizedBox(height: 8),
              _profileAction(
                Icons.stars_rounded,
                'Loyalty & referrals',
                '$points points • Earn ₹100 demo credit per referral',
                _showLoyalty,
              ),
              _profileAction(
                Icons.workspace_premium_outlined,
                'Membership & AMC',
                'Servia Plus membership and annual maintenance plans',
                _showMembership,
              ),
              _profileAction(
                Icons.event_repeat_rounded,
                'Recurring bookings',
                plans.isEmpty
                    ? 'Set up weekly or monthly visits and AMC schedules'
                    : '$activePlans active plan(s) • ${plans.length} total',
                () async {
                  await showRecurringPlansSheet(
                    context,
                    uid: session.userId!,
                    onChanged: () => setState(() {}),
                  );
                  if (mounted) setState(() {});
                },
              ),
              _profileAction(
                Icons.favorite_border_rounded,
                'Favourites',
                '${data['favorites'] ?? 0} saved services',
                _showFavorites,
              ),
              _profileAction(
                Icons.history_rounded,
                'Recently viewed',
                'Jump back to services you opened',
                _showRecentlyViewed,
              ),
              const SizedBox(height: 12),
              const SectionHeader(
                title: 'Help & safety',
                icon: Icons.health_and_safety_rounded,
              ),
              const SizedBox(height: 8),
              _profileAction(
                Icons.notifications_outlined,
                'Notifications',
                'Booking updates, chats and alerts',
                () => showNotificationsSheet(context, ref),
              ),
              _profileAction(
                Icons.notifications_active_outlined,
                'Notification preferences',
                'Choose which alerts appear in your inbox',
                () => showNotificationPreferencesSheet(context, ref),
              ),
              _profileAction(
                Icons.gavel_rounded,
                'Dispute centre',
                disputes.isEmpty
                    ? 'Raise and track disputes on your bookings'
                    : '${disputes.length} dispute(s) • $openDisputes open',
                () async {
                  await showDisputeListSheet(
                    context,
                    ref,
                    role: 'customer',
                    onChanged: () => setState(() {}),
                  );
                  if (mounted) setState(() {});
                },
              ),
              _profileAction(
                Icons.support_agent_rounded,
                'Help & support tickets',
                'Chat with support and track issues',
                () => showSupportSheet(
                  context,
                  role: 'customer',
                  userId: session.userId,
                ),
              ),
              _profileAction(
                Icons.sos_outlined,
                'Safety / SOS',
                'Raise a local safety report (demo)',
                _showSos,
              ),
              _profileAction(
                Icons.info_outline_rounded,
                'About & app limits',
                'Local demo capabilities and limitations',
                () => showAboutDialog(
                  context: context,
                  applicationName: 'Servia',
                  applicationVersion: '1.1.0',
                  applicationIcon: const Icon(Icons.home_repair_service_rounded,
                      color: ServiaTheme.orange, size: 36),
                  children: const [
                    SizedBox(height: 8),
                    Text(
                      'Offline-first home services demo built with Flutter, Riverpod and local SQLite.\n\nLimits:\n• Payments, wallet, refunds and memberships are simulated. No real money moves.\n• Chat, notifications and SOS are stored locally in SQLite. No real-time backend, push, GPS tracking or emergency dispatch is connected.\n• Data is stored on this device/browser only; it does not sync across devices.',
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

  void _manageAddresses() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.7,
          child: const _AddressSheet(),
        ),
      ),
    ).then((_) => ref.invalidate(addressesProvider));
  }

  void _showFavorites() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.65,
          child: const _FavoritesSheet(),
        ),
      ),
    ).then((_) => _loadFavorites());
  }

  Future<void> _showRecentlyViewed() async {
    final list = await ref
        .read(dbProvider)
        .getRecentlyViewed(ref.read(sessionProvider).userId!);
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          const Text(
            'Recently viewed',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
          ),
          const SizedBox(height: 8),
          if (list.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('No recently viewed services yet.'),
            ),
          ...list.map(
            (s) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.history_rounded),
              title: Text('${s['name']}'),
              subtitle: Text(
                '${s['category_name']} • ${fmtMoney((s['price'] as num?)?.toDouble() ?? 0)}',
              ),
              trailing: TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _openBookingSheet(s);
                },
                child: const Text('Book'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showLoyalty() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.72,
          child: const _LoyaltySheet(),
        ),
      ),
    ).then((_) => setState(() {}));
  }

  void _showMembership() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.82,
          child: const _MembershipSheet(),
        ),
      ),
    ).then((_) => setState(() {}));
  }

  void _showSos() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.72,
          child: const _SosSheet(),
        ),
      ),
    );
  }

  Future<bool> _simulatePayment(
    BuildContext context,
    double amount,
    String method,
    String label,
  ) {
    return _simulateDemoPayment(context, amount, method, label);
  }
}

/// Local-only payment simulation dialog shared by booking checkout and wallet
/// top-ups. Returns true for "simulate success" and false otherwise.
Future<bool> _simulateDemoPayment(
  BuildContext context,
  double amount,
  String method,
  String label,
) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(
        Icons.payments_outlined,
        color: ServiaTheme.orange,
        size: 32,
      ),
      title: Text('$method (Demo)'),
      content: Text(
        '$label\n\nAmount: ${fmtMoney(amount)}\n\nThis is a local simulation. No real money is charged or transferred.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Simulate failure'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Simulate success'),
        ),
      ],
    ),
  );
  return result == true;
}

// ---------------------------------------------------------------------------
// BOOKING SHEET
// ---------------------------------------------------------------------------
