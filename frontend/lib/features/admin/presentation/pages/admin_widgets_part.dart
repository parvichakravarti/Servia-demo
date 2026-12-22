part of 'admin_portal.dart';

class _AdminRevenueBars extends StatelessWidget {
  final List<Map<String, Object?>> revenue;
  const _AdminRevenueBars({required this.revenue});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (revenue.isEmpty) {
      return Text(
        'No successful demo payments yet. Paid bookings will show up here for the last 7 days.',
        style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
      );
    }
    final rows = revenue.reversed.toList();
    final maxVal = rows.fold<double>(
      0,
      (p, r) => ((r['total'] as num?)?.toDouble() ?? 0) > p
          ? (r['total'] as num?)!.toDouble()
          : p,
    );
    return SizedBox(
      height: 112,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final r in rows)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      fmtMoney((r['total'] as num?)?.toDouble() ?? 0),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Container(
                      height: maxVal <= 0
                          ? 6
                          : 8 +
                              (((r['total'] as num?)?.toDouble() ?? 0) /
                                      maxVal) *
                                  52,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0xFF60A5FA),
                            Color(0xFF1D4ED8),
                          ],
                        ),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(7),
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      fmtDateShort('${r['day']}').replaceAll(' 20', ' '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Provider KYC docs sheet (admin reviews documents)
// ---------------------------------------------------------------------------

class _ProviderDocsSheet extends ConsumerStatefulWidget {
  final int userId;
  final String providerName;
  const _ProviderDocsSheet({
    required this.userId,
    required this.providerName,
  });

  @override
  ConsumerState<_ProviderDocsSheet> createState() => _ProviderDocsSheetState();
}

class _ProviderDocsSheetState extends ConsumerState<_ProviderDocsSheet> {
  late Future<List<Map<String, Object?>>> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = ref.read(dbProvider).getProviderDocuments(widget.userId);
  }

  Future<void> _review(Map<String, Object?> d, String status) async {
    await ref.read(dbProvider).reviewProviderDocument(
          docId: '${d['id']}',
          status: status,
          note: status == 'APPROVED'
              ? 'Approved by admin'
              : 'Rejected by admin (demo)',
        );
    if (!mounted) return;
    showServiaSnack(context, 'Document marked $status.');
    setState(_reload);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'KYC documents • ${widget.providerName}',
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
          ),
          const SizedBox(height: 2),
          Text(
            'Local references submitted by the provider. Approving documents is informational; use Approve on the provider card to verify the provider.',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: FutureBuilder<List<Map<String, Object?>>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snap.data ?? const <Map<String, Object?>>[];
                if (docs.isEmpty) {
                  return const EmptyState(
                    icon: Icons.folder_off_outlined,
                    title: 'No KYC documents submitted',
                    subtitle:
                        'Ask the provider to submit documents from Provider Portal → Profile → KYC documents.',
                  );
                }
                return ListView.separated(
                  itemCount: docs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final d = docs[i];
                    final status = '${d['review_status'] ?? 'PENDING'}';
                    return SoftCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.description_outlined,
                                color: ServiaTheme.orange,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${d['document_type']}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              StatusBadge(status),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${d['local_path']}',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Submitted ${fmtDate('${d['created_at']}')}'
                            '${'${d['review_note'] ?? ''}'.trim().isNotEmpty ? ' • Note: ${d['review_note']}' : ''}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              OutlinedButton.icon(
                                onPressed: status == 'APPROVED'
                                    ? null
                                    : () => _review(d, 'APPROVED'),
                                icon: const Icon(Icons.check_rounded, size: 16),
                                label: const Text('Approve doc'),
                              ),
                              OutlinedButton.icon(
                                onPressed: status == 'REJECTED'
                                    ? null
                                    : () => _review(d, 'REJECTED'),
                                icon: const Icon(Icons.close_rounded, size: 16),
                                label: const Text('Reject doc'),
                              ),
                            ],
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
// Admin settings tab (announcement, account, local backup)
// ---------------------------------------------------------------------------

class _AdminSettingsTab extends ConsumerStatefulWidget {
  const _AdminSettingsTab();

  @override
  ConsumerState<_AdminSettingsTab> createState() => _AdminSettingsTabState();
}

class _AdminSettingsTabState extends ConsumerState<_AdminSettingsTab> {
  final _announcement = TextEditingController();
  final _supportNote = TextEditingController();
  bool _loading = true;
  bool _savingAnnouncement = false;
  bool _savingSupport = false;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = ref.read(dbProvider);
    final a = await db.getSetting('app_announcement') ?? '';
    final s = await db.getSetting('app_support_note') ?? '';
    if (!mounted) return;
    _announcement.text = a;
    _supportNote.text = s;
    setState(() => _loading = false);
  }

  @override
  void dispose() {
    _announcement.dispose();
    _supportNote.dispose();
    super.dispose();
  }

  Future<void> _saveAnnouncement(String value) async {
    setState(() => _savingAnnouncement = true);
    await ref.read(dbProvider).setSetting('app_announcement', value.trim());
    if (!mounted) return;
    setState(() => _savingAnnouncement = false);
    showServiaSnack(
      context,
      value.trim().isEmpty
          ? 'Announcement banner cleared.'
          : 'Announcement saved. It now shows on the customer home page.',
    );
  }

  Future<void> _saveSupportNote() async {
    setState(() => _savingSupport = true);
    await ref
        .read(dbProvider)
        .setSetting('app_support_note', _supportNote.text.trim());
    if (!mounted) return;
    setState(() => _savingSupport = false);
    showServiaSnack(context, 'Support note saved.');
  }

  Future<void> _copyBackup() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final data = await ref.read(dbProvider).exportData();
      final json = const JsonEncoder.withIndent('  ').convert(data);
      await Clipboard.setData(ClipboardData(text: json));
      final tableCount = data.entries.where((e) => e.value is List).length;
      final rowCount = data.entries
          .where((e) => e.value is List)
          .fold<int>(0, (p, e) => p + (e.value as List).length);
      if (!mounted) return;
      showServiaSnack(
        context,
        'JSON backup copied to clipboard ($tableCount tables, $rowCount rows, ${(json.length / 1024).toStringAsFixed(1)} KB). Note: contains local demo data including password hashes.',
      );
    } catch (e) {
      if (mounted) {
        showServiaSnack(context, 'Could not export backup: $e', error: true);
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _downloadSummary() async {
    try {
      final db = ref.read(dbProvider);
      final stats = await db.getAdminStats();
      final top = await db.getTopServices();
      final doc = await PdfService.simpleReport(
        'Servia Admin Summary (DEMO)',
        ['Metric', 'Value'],
        [
          ['Customers', '${stats['totalCustomers'] ?? 0}'],
          ['Providers', '${stats['totalProviders'] ?? 0}'],
          ['Pending KYC', '${stats['pendingKyc'] ?? 0}'],
          ['Total bookings', '${stats['totalBookings'] ?? 0}'],
          ['Completed', '${stats['completedBookings'] ?? 0}'],
          ['Demo revenue', '${stats['demoRevenue'] ?? 0}'],
          ['Approved refunds', '${stats['refundAmount'] ?? 0}'],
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

  Widget _tile(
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

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
      children: [
        const PageHeader(
          title: 'Settings',
          subtitle:
              'Announcements, admin account, local data backup and demo limits.',
          icon: Icons.settings_rounded,
        ),
        const SizedBox(height: 14),
        if (_loading) const LinearProgressIndicator(),
        const SectionHeader(
          title: 'Customer announcement',
          subtitle: 'Shown as a banner at the top of the Customer home page',
          icon: Icons.campaign_rounded,
        ),
        const SizedBox(height: 8),
        SoftCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _announcement,
                maxLines: 3,
                maxLength: 240,
                decoration: const InputDecoration(
                  labelText: 'Announcement message',
                  hintText:
                      'e.g. Festive offer: Use WELCOME50 for ₹50 off your first booking!',
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: _savingAnnouncement
                        ? null
                        : () => _saveAnnouncement(_announcement.text),
                    icon: const Icon(Icons.save_rounded, size: 18),
                    label: const Text('Save announcement'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _savingAnnouncement
                        ? null
                        : () {
                            _announcement.clear();
                            _saveAnnouncement('');
                          },
                    icon: const Icon(Icons.clear_rounded, size: 16),
                    label: const Text('Clear banner'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const SectionHeader(
          title: 'Support contact note',
          subtitle: 'Saved locally for your support team reference',
          icon: Icons.support_agent_rounded,
        ),
        const SizedBox(height: 8),
        SoftCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _supportNote,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Internal support note',
                  hintText: 'e.g. Support hours 9 AM – 9 PM, demo support only',
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton.icon(
                  onPressed: _savingSupport ? null : _saveSupportNote,
                  icon: const Icon(Icons.save_rounded, size: 18),
                  label: const Text('Save note'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const SectionHeader(
          title: 'Admin account',
          icon: Icons.badge_rounded,
        ),
        const SizedBox(height: 8),
        _tile(
          Icons.edit_rounded,
          'Edit account details',
          '${session.name} • ${session.username}',
          () async {
            await showEditAccountDialog(context, ref);
            if (mounted) setState(() {});
          },
        ),
        _tile(
          Icons.lock_outline_rounded,
          'Change password',
          'Update your local admin login password',
          () => showChangePasswordDialog(context, ref),
        ),
        _tile(
          Icons.notifications_outlined,
          'Notifications',
          'Refund requests, reassignment alerts and support activity',
          () => showNotificationsSheet(context, ref),
        ),
        const SizedBox(height: 18),
        const SectionHeader(
          title: 'Data & backup',
          icon: Icons.backup_rounded,
        ),
        const SizedBox(height: 8),
        SoftCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'All Servia data lives in the local SQLite database on this device/browser. Export a JSON snapshot or a PDF summary for your records.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: _exporting ? null : _copyBackup,
                    icon: const Icon(Icons.copy_all_rounded, size: 18),
                    label: const Text('Copy JSON backup'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _downloadSummary,
                    icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                    label: const Text('Summary PDF'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'The JSON backup includes local demo data (including salted password hashes). Keep it private. To restore a backup, validate it and import with merge or wipe-and-replace in Demo studio.',
                style:
                    TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const InfoBanner(
          icon: Icons.info_outline_rounded,
          title: 'About this build & limits',
          message:
              'Offline-first demo: payments, wallet, refunds, memberships and payouts are simulated. No seeded demo accounts — create accounts from the login screen (first admin self-registers). Chat, notifications, SOS and support tickets are stored locally in SQLite with no real-time backend, push or GPS. Data does not sync across devices.',
          color: ServiaTheme.warning,
        ),
      ],
    );
  }
}
