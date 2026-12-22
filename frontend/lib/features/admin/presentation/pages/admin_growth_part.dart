part of 'admin_portal.dart';

Future<bool> _growthConfirm(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  bool destructive = false,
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
          style: destructive
              ? ElevatedButton.styleFrom(
                  backgroundColor: ServiaTheme.danger,
                  foregroundColor: Colors.white,
                )
              : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok == true;
}

// ---------------------------------------------------------------------------
// Admin: provider payouts review
// ---------------------------------------------------------------------------

class _AdminPayoutsTab extends ConsumerStatefulWidget {
  const _AdminPayoutsTab();

  @override
  ConsumerState<_AdminPayoutsTab> createState() => _AdminPayoutsTabState();
}

class _AdminPayoutsTabState extends ConsumerState<_AdminPayoutsTab> {
  String _filter = 'ALL';
  bool _busy = false;

  Future<List<Map<String, Object?>>> _load() =>
      ref.read(dbProvider).getPayoutRequests();

  Future<void> _exportCsv() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final csv = await ref.read(dbProvider).csvPayouts();
      final msg = await shareCsvText('servia-payouts.csv', csv);
      if (mounted) showServiaSnack(context, msg);
    } catch (e) {
      if (mounted) {
        showServiaSnack(context, 'Could not export payouts: $e', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _review(Map<String, Object?> req, String action) async {
    if (_busy) return;
    final adminId = ref.read(sessionProvider).userId;
    if (adminId == null) return;
    final noteCtrl = TextEditingController();
    final titles = {
      'APPROVE': 'Approve payout?',
      'REJECT': 'Reject payout?',
      'PAID': 'Mark payout as paid?',
    };
    final bodies = {
      'APPROVE':
          'Approve ${fmtMoney((req['amount'] as num?)?.toDouble() ?? 0)} for ${req['provider_name'] ?? 'provider'}? It will move to APPROVED and wait for transfer.',
      'REJECT':
          'Reject this payout request? The reserved amount returns to the provider\'s available balance.',
      'PAID':
          'Mark this payout as PAID? A simulated transfer reference will be generated and the provider notified.',
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titles[action] ?? 'Review payout'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(bodies[action] ?? ''),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Admin note (optional)',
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
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    final note = noteCtrl.text.trim();
    noteCtrl.dispose();
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final err = await ref.read(dbProvider).reviewPayout(
          payoutId: '${req['id']}',
          adminUserId: adminId,
          action: action,
          adminNote: note.isEmpty ? null : note,
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      // Force FutureBuilder to re-run against the same future factory.
    });
    showServiaSnack(
      context,
      err ??
          switch (action) {
            'APPROVE' => 'Payout approved.',
            'REJECT' => 'Payout rejected and amount released.',
            _ => 'Payout marked as PAID.',
          },
      error: err != null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: () async => setState(() {}),
      child: FutureBuilder<List<Map<String, Object?>>>(
        future: _load(),
        builder: (context, snap) {
          final all = snap.data ?? const <Map<String, Object?>>[];
          final filtered = _filter == 'ALL'
              ? all
              : all.where((r) => '${r['status']}' == _filter).toList();
          double sumOf(Iterable<Map<String, Object?>> rows) =>
              rows.fold<double>(
                0,
                (a, r) => a + ((r['amount'] as num?)?.toDouble() ?? 0),
              );
          final pending = all
              .where((r) => ['PENDING', 'APPROVED'].contains('${r['status']}'));
          final paid = all.where((r) => '${r['status']}' == 'PAID').toList();
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
            children: [
              PageHeader(
                title: 'Payouts',
                subtitle:
                    'Review provider withdrawal requests. All transfers are simulated.',
                icon: Icons.account_balance_wallet_rounded,
                actions: [
                  IconButton.filledTonal(
                    tooltip: 'Refresh payouts',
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
                    label: 'Pending / approved',
                    value: fmtMoney(sumOf(pending)),
                    icon: Icons.hourglass_top_rounded,
                    color: ServiaTheme.warning,
                    caption: '${pending.length} request(s)',
                  ),
                  StatCard(
                    label: 'Paid out',
                    value: fmtMoney(sumOf(paid)),
                    icon: Icons.verified_rounded,
                    color: ServiaTheme.success,
                    caption: '${paid.length} request(s)',
                  ),
                  StatCard(
                    label: 'Total requests',
                    value: '${all.length}',
                    icon: Icons.receipt_long_rounded,
                    color: ServiaTheme.info,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _exportCsv,
                  icon: const Icon(Icons.table_view_rounded, size: 17),
                  label: const Text('Export payouts CSV'),
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final s in const [
                      'ALL',
                      'PENDING',
                      'APPROVED',
                      'PAID',
                      'REJECTED'
                    ]) ...[
                      ChoicePill(
                        label: s == 'ALL'
                            ? 'All (${all.length})'
                            : '$s (${all.where((r) => '${r['status']}' == s).length})',
                        selected: _filter == s,
                        onTap: () => setState(() => _filter = s),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (snap.connectionState == ConnectionState.waiting)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (filtered.isEmpty)
                EmptyState(
                  icon: Icons.payments_outlined,
                  title: all.isEmpty
                      ? 'No payout requests yet'
                      : 'No $_filter payouts',
                  subtitle: all.isEmpty
                      ? 'When a provider requests a withdrawal from their available balance, it will appear here for review.'
                      : 'Try another status filter.',
                )
              else
                for (final r in filtered)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SoftCard(
                      padding: const EdgeInsets.all(13),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${r['provider_name'] ?? 'Provider'}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                fmtMoney(
                                    (r['amount'] as num?)?.toDouble() ?? 0),
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                  color: scheme.primary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              StatusBadge('${r['status'] ?? 'PENDING'}'),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${r['provider_phone'] ?? ''} • requested ${fmtDate('${r['requested_at']}')}'
                            '${'${r['reviewed_at'] ?? ''}'.isNotEmpty ? ' • reviewed ${fmtDateShort('${r['reviewed_at']}')}' : ''}'
                            '${'${r['paid_at'] ?? ''}'.isNotEmpty ? ' • paid ${fmtDateShort('${r['paid_at']}')}' : ''}'
                            '${'${r['payout_ref'] ?? ''}'.isNotEmpty ? ' • ${r['payout_ref']}' : ''}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          if ('${r['note'] ?? ''}'.trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'Provider note: ${r['note']}',
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                          if ('${r['admin_note'] ?? ''}'.trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                'Admin note: ${r['admin_note']}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          if (['PENDING', 'APPROVED']
                              .contains('${r['status']}')) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                if ('${r['status']}' == 'PENDING')
                                  ElevatedButton.icon(
                                    onPressed: _busy
                                        ? null
                                        : () => _review(r, 'APPROVE'),
                                    icon: const Icon(Icons.check_rounded,
                                        size: 16),
                                    label: const Text('Approve'),
                                  ),
                                if ('${r['status']}' == 'APPROVED')
                                  ElevatedButton.icon(
                                    onPressed:
                                        _busy ? null : () => _review(r, 'PAID'),
                                    icon: const Icon(Icons.payments_rounded,
                                        size: 16),
                                    label: const Text('Mark paid'),
                                  ),
                                OutlinedButton.icon(
                                  onPressed:
                                      _busy ? null : () => _review(r, 'REJECT'),
                                  icon:
                                      const Icon(Icons.close_rounded, size: 16),
                                  label: const Text('Reject'),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Admin: dispute centre queue
// ---------------------------------------------------------------------------

class _AdminDisputesTab extends ConsumerStatefulWidget {
  const _AdminDisputesTab();

  @override
  ConsumerState<_AdminDisputesTab> createState() => _AdminDisputesTabState();
}

class _AdminDisputesTabState extends ConsumerState<_AdminDisputesTab> {
  String _filter = 'ALL';
  bool _busy = false;

  Future<List<Map<String, Object?>>> _load() =>
      ref.read(dbProvider).getDisputes();

  Future<void> _exportCsv() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final csv = await ref.read(dbProvider).csvDisputes();
      final msg = await shareCsvText('servia-disputes.csv', csv);
      if (mounted) showServiaSnack(context, msg);
    } catch (e) {
      if (mounted) {
        showServiaSnack(context, 'Could not export disputes: $e', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: () async => setState(() {}),
      child: FutureBuilder<List<Map<String, Object?>>>(
        future: _load(),
        builder: (context, snap) {
          final all = snap.data ?? const <Map<String, Object?>>[];
          final filtered = _filter == 'ALL'
              ? all
              : all.where((d) => '${d['status']}' == _filter).toList();
          final open = all.where(
              (d) => ['OPEN', 'UNDER_REVIEW'].contains('${d['status']}'));
          final breachedOrOld = all.where((d) {
            final t = DateTime.tryParse('${d['created_at'] ?? ''}');
            return ['OPEN', 'UNDER_REVIEW'].contains('${d['status']}') &&
                t != null &&
                DateTime.now().difference(t).inHours >= 24;
          }).length;
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
            children: [
              PageHeader(
                title: 'Disputes',
                subtitle:
                    'Booking-linked dispute centre. Reply to customers and providers, then resolve with a refund, wallet credit or no action.',
                icon: Icons.gavel_rounded,
                actions: [
                  IconButton.filledTonal(
                    tooltip: 'Refresh disputes',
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
                    label: 'Open disputes',
                    value: '${open.length}',
                    icon: Icons.report_problem_outlined,
                    color: ServiaTheme.coralDeep,
                    caption: '${all.length} total',
                  ),
                  StatCard(
                    label: 'Open > 24h',
                    value: '$breachedOrOld',
                    icon: Icons.timer_outlined,
                    color: ServiaTheme.warning,
                    caption: 'AGEING',
                  ),
                  StatCard(
                    label: 'Resolved',
                    value: '${all.where((d) => [
                          'RESOLVED',
                          'REJECTED',
                          'WITHDRAWN'
                        ].contains('${d['status']}')).length}',
                    icon: Icons.task_alt_rounded,
                    color: ServiaTheme.success,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _exportCsv,
                  icon: const Icon(Icons.table_view_rounded, size: 17),
                  label: const Text('Export disputes CSV'),
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final s in const [
                      'ALL',
                      'OPEN',
                      'UNDER_REVIEW',
                      'RESOLVED',
                      'REJECTED',
                      'WITHDRAWN'
                    ]) ...[
                      ChoicePill(
                        label: s == 'ALL'
                            ? 'All (${all.length})'
                            : '${s.replaceAll('_', ' ')} (${all.where((d) => '${d['status']}' == s).length})',
                        selected: _filter == s,
                        onTap: () => setState(() => _filter = s),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (snap.connectionState == ConnectionState.waiting)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (filtered.isEmpty)
                EmptyState(
                  icon: Icons.gavel_rounded,
                  title: all.isEmpty
                      ? 'No disputes yet'
                      : 'No ${_filter.replaceAll('_', ' ').toLowerCase()} disputes',
                  subtitle: all.isEmpty
                      ? 'Customers can raise a dispute from a completed booking. It will appear here with its full conversation.'
                      : 'Try another status filter.',
                )
              else
                for (final d in filtered)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SoftCard(
                      padding: const EdgeInsets.all(13),
                      onTap: () async {
                        await showDisputeRoomSheet(
                          context,
                          ref,
                          disputeId: '${d['id']}',
                          role: 'admin',
                          onChanged: () => setState(() {}),
                        );
                        if (mounted) setState(() {});
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${d['title']}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 14.5,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              StatusBadge('${d['status']}'),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${d['category']} • ${d['booking_number'] ?? shortId('${d['booking_id'] ?? ''}')} • ${d['service_name'] ?? ''}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Customer ${d['customer_name'] ?? '-'} vs provider ${d['provider_name'] ?? '-'} • raised ${fmtDateShort('${d['created_at']}')} • ${d['message_count'] ?? 0} message(s)',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          if ('${d['resolution_note'] ?? ''}'.trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'Resolution: ${'${d['resolution_type'] ?? ''}'.replaceAll('_', ' ')} ${(d['resolution_amount'] as num? ?? 0) > 0 ? fmtMoney((d['resolution_amount'] as num?)?.toDouble() ?? 0) : ''} — ${d['resolution_note']}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Open conversation & manage →',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: scheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Admin: Demo Studio (seed, reset, validated backup restore)
// ---------------------------------------------------------------------------

class _AdminDemoStudioTab extends ConsumerStatefulWidget {
  const _AdminDemoStudioTab();

  @override
  ConsumerState<_AdminDemoStudioTab> createState() =>
      _AdminDemoStudioTabState();
}

class _AdminDemoStudioTabState extends ConsumerState<_AdminDemoStudioTab> {
  final _json = TextEditingController();
  Map<String, Object?>? _validation;
  String _mode = 'merge';
  bool _busy = false;

  @override
  void dispose() {
    _json.dispose();
    super.dispose();
  }

  Future<void> _seed() async {
    if (_busy) return;
    final ok = await _growthConfirm(
      context,
      title: 'Load demo workspace?',
      message:
          'Creates (or reuses) the demo admin, demo customer and two demo providers with sample bookings, a quote, a recurring plan, an AMC subscription, a dispute and a support ticket. Existing data is kept.',
      confirmLabel: 'Load demo workspace',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final err = await ref
        .read(dbProvider)
        .seedDemoWorkspace(adminUserId: ref.read(sessionProvider).userId);
    if (!mounted) return;
    setState(() => _busy = false);
    showServiaSnack(
      context,
      err ??
          'Demo workspace loaded. Sign in as demo_customer / Demo@123 to explore it.',
      error: err != null,
    );
  }

  Future<void> _reset() async {
    if (_busy) return;
    final ok = await _growthConfirm(
      context,
      title: 'Reset entire workspace?',
      message:
          'This permanently deletes all bookings, users, payments, chats, disputes and other workspace data, keeps only your current administrator account, and reloads the catalogue plus the demo workspace. This cannot be undone.',
      confirmLabel: 'Reset everything',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final err = await ref
        .read(dbProvider)
        .resetDemoWorkspace(adminUserId: ref.read(sessionProvider).userId!);
    if (!mounted) return;
    setState(() => _busy = false);
    showServiaSnack(
      context,
      err ??
          'Workspace reset. Your admin account was kept and fresh demo data was loaded.',
      error: err != null,
    );
  }

  Future<void> _copyBackup() async {
    if (_busy) return;
    setState(() => _busy = true);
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
        'JSON backup copied to clipboard ($tableCount tables, $rowCount rows, ${(json.length / 1024).toStringAsFixed(1)} KB). It contains local demo data including password hashes — keep it private.',
      );
    } catch (e) {
      if (mounted) {
        showServiaSnack(context, 'Could not export backup: $e', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pasteClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (!mounted) return;
    if (text.trim().isEmpty) {
      showServiaSnack(context, 'Clipboard is empty.', error: true);
      return;
    }
    setState(() {
      _json.text = text;
      _validation = null;
    });
  }

  void _validate() {
    final raw = _json.text.trim();
    dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (e) {
      setState(() {
        _validation = {
          'ok': false,
          'errors': ['Backup is not valid JSON: $e'],
          'tables': <String, int>{},
          'version': null,
          'exportedAt': null,
        };
      });
      return;
    }
    final report = ref.read(dbProvider).validateBackup(decoded);
    setState(() => _validation = report);
  }

  Future<void> _restore() async {
    if (_busy) return;
    final report = _validation;
    if (report == null || report['ok'] != true) {
      showServiaSnack(context, 'Validate the backup JSON first.', error: true);
      return;
    }
    final wipe = _mode == 'wipe';
    final ok = await _growthConfirm(
      context,
      title: wipe ? 'Wipe and restore backup?' : 'Merge backup into workspace?',
      message: wipe
          ? 'All current workspace tables will be cleared, then replaced with rows from the backup. Your current admin account is kept only if present in the backup; otherwise the restore is cancelled to avoid locking you out.'
          : 'Rows from the backup are inserted by id, replacing matching rows (INSERT OR REPLACE). Other existing rows stay in place. Your current admin account must still exist after the restore.',
      confirmLabel: wipe ? 'Wipe & restore' : 'Merge backup',
      destructive: wipe,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final err = await ref.read(dbProvider).importBackup(
          _json.text.trim(),
          adminUserId: ref.read(sessionProvider).userId!,
          wipe: wipe,
        );
    if (!mounted) return;
    setState(() => _busy = false);
    showServiaSnack(
      context,
      err ??
          (wipe
              ? 'Backup restored (workspace replaced).'
              : 'Backup merged into the workspace.'),
      error: err != null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final report = _validation;
    final errors =
        (report?['errors'] as List?)?.map((e) => '$e').toList() ?? const [];
    final tables = (report?['tables'] as Map?)?.cast<String, int>() ??
        const <String, int>{};
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
      children: [
        const PageHeader(
          title: 'Demo studio',
          subtitle:
              'Seed or reset the demo workspace and export, validate or restore JSON backups.',
          icon: Icons.science_rounded,
        ),
        const SizedBox(height: 14),
        InfoBanner(
          icon: Icons.info_outline_rounded,
          title: 'Demo accounts (password Demo@123)',
          message:
              'demo_admin / 9111100001 • demo_customer / 9111100002 • demo_provider / 9111100003 • demo_provider2 / 9111100004. Seeding keeps existing data; use Reset for a completely clean workspace.',
          color: ServiaTheme.info,
        ),
        const SizedBox(height: 14),
        const SectionHeader(
          title: 'Demo workspace',
          icon: Icons.auto_awesome_rounded,
        ),
        const SizedBox(height: 8),
        SoftCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Seed creates a realistic workspace: a demo admin, customer and two approved online providers with bookings at every stage, a captured payment, a pending quote, a recurring plan due today, an AMC subscription, an open dispute and a support ticket.',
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
                    onPressed: _busy ? null : _seed,
                    icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                    label: const Text('Load demo workspace'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _reset,
                    icon: const Icon(Icons.restart_alt_rounded, size: 18),
                    label: const Text('Reset workspace'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Reset deletes all workspace rows except your current admin account, reloads the seeded catalogue and then loads the demo workspace.',
                style:
                    TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const SectionHeader(
          title: 'Backup & restore',
          icon: Icons.backup_rounded,
        ),
        const SizedBox(height: 8),
        SoftCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: _busy ? null : _copyBackup,
                    icon: const Icon(Icons.copy_all_rounded, size: 18),
                    label: const Text('Copy JSON backup'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _pasteClipboard,
                    icon: const Icon(Icons.content_paste_rounded, size: 17),
                    label: const Text('Paste from clipboard'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _json,
                maxLines: 6,
                minLines: 3,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5),
                decoration: const InputDecoration(
                  labelText: 'Backup JSON',
                  hintText: 'Paste a Servia JSON backup here, then validate.',
                  alignLabelWithHint: true,
                ),
                onChanged: (_) => setState(() => _validation = null),
              ),
              const SizedBox(height: 10),
              Text(
                'Restore mode',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChoicePill(
                    label: 'Merge (INSERT OR REPLACE)',
                    selected: _mode == 'merge',
                    onTap: () => setState(() => _mode = 'merge'),
                  ),
                  ChoicePill(
                    label: 'Wipe & replace',
                    selected: _mode == 'wipe',
                    onTap: () => setState(() => _mode = 'wipe'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed:
                        _busy || _json.text.trim().isEmpty ? null : _validate,
                    icon: const Icon(Icons.fact_check_outlined, size: 17),
                    label: const Text('Validate backup'),
                  ),
                  ElevatedButton.icon(
                    onPressed: (_busy ||
                            report?['ok'] != true ||
                            _json.text.trim().isEmpty)
                        ? null
                        : _restore,
                    icon: const Icon(Icons.restore_rounded, size: 17),
                    label: Text(
                      _mode == 'wipe' ? 'Wipe & restore' : 'Restore backup',
                    ),
                  ),
                ],
              ),
              if (report != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: (report['ok'] == true
                            ? ServiaTheme.success
                            : ServiaTheme.danger)
                        .withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report['ok'] == true
                            ? 'Backup is valid — ready to restore.'
                            : 'Backup has ${errors.length} problem(s)',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                          color: report['ok'] == true
                              ? ServiaTheme.success
                              : ServiaTheme.danger,
                        ),
                      ),
                      if (report['version'] != null ||
                          report['exportedAt'] != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            'Version ${report['version'] ?? '-'} • exported ${report['exportedAt'] ?? '-'}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      if (tables.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            '${tables.length} table(s), ${tables.values.fold<int>(0, (a, b) => a + b)} row(s): ${tables.entries.map((e) => '${e.key}=${e.value}').join(', ')}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      for (final e in errors.take(8))
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            '• $e',
                            style: const TextStyle(
                              fontSize: 12,
                              color: ServiaTheme.danger,
                            ),
                          ),
                        ),
                      if (errors.length > 8)
                        Text(
                          '…and ${errors.length - 8} more',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: ServiaTheme.danger,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                'Backups include local demo data and salted password hashes. Keep them private. Restoring does not sign you out; the current admin account must exist after restore or it is cancelled safely.',
                style:
                    TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Admin: ops scorecards, SLA queue, CSV exports and dispatch settings
// ---------------------------------------------------------------------------

class _AdminOpsTab extends ConsumerStatefulWidget {
  const _AdminOpsTab();

  @override
  ConsumerState<_AdminOpsTab> createState() => _AdminOpsTabState();
}

class _AdminOpsTabState extends ConsumerState<_AdminOpsTab> {
  String _slaFilter = 'ALL';
  String? _exporting;
  int _timeout = 10;
  bool _savingTimeout = false;
  bool _sweeping = false;
  int _refreshTick = 0;

  Future<Map<String, Object?>> _ops() =>
      ref.read(dbProvider).getOpsScorecards();
  Future<List<Map<String, Object?>>> _sla() =>
      ref.read(dbProvider).getSlaQueue();
  Future<List<Map<String, Object?>>> _providers() =>
      ref.read(dbProvider).getProviderScorecards();

  @override
  void initState() {
    super.initState();
    _loadTimeout();
  }

  Future<void> _loadTimeout() async {
    final minutes = await ref.read(dbProvider).getDispatchTimeoutMinutes();
    if (mounted) setState(() => _timeout = minutes);
  }

  Future<void> _saveTimeout() async {
    if (_savingTimeout) return;
    setState(() => _savingTimeout = true);
    await ref.read(dbProvider).setDispatchTimeoutMinutes(_timeout);
    if (!mounted) return;
    setState(() => _savingTimeout = false);
    showServiaSnack(context,
        'Dispatch accept timeout saved: $_timeout minute${_timeout == 1 ? '' : 's'}.');
  }

  Future<void> _sweepTimeouts() async {
    if (_sweeping) return;
    setState(() => _sweeping = true);
    final count = await ref.read(dbProvider).processDispatchTimeouts();
    if (!mounted) return;
    setState(() {
      _sweeping = false;
      _refreshTick++;
    });
    showServiaSnack(
      context,
      count == 0
          ? 'No offers have passed their accept deadline.'
          : 'Expired $count offer(s). Reassignment was attempted for each.',
    );
  }

  Future<void> _export(String label, Future<String> Function() builder) async {
    if (_exporting != null) return;
    setState(() => _exporting = label);
    try {
      final csv = await builder();
      final msg = await shareCsvText(
          'servia-${label.toLowerCase().replaceAll(' ', '-')}.csv', csv);
      if (mounted) showServiaSnack(context, msg);
    } catch (e) {
      if (mounted) {
        showServiaSnack(context, 'Could not export $label: $e', error: true);
      }
    } finally {
      if (mounted) setState(() => _exporting = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.read(dbProvider);
    final scheme = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: () async => setState(() => _refreshTick++),
      child: FutureBuilder<List<Object?>>(
        key: ValueKey(_refreshTick),
        future: Future.wait<Object?>([_ops(), _sla(), _providers()]),
        builder: (context, snap) {
          final loading =
              snap.connectionState == ConnectionState.waiting && !snap.hasData;
          final ops = (snap.data?[0] as Map?)?.cast<String, Object?>() ??
              const <String, Object?>{};
          final sla = (snap.data?[1] as List?)?.cast<Map<String, Object?>>() ??
              const <Map<String, Object?>>[];
          final providers =
              (snap.data?[2] as List?)?.cast<Map<String, Object?>>() ??
                  const <Map<String, Object?>>[];
          final slaFiltered = switch (_slaFilter) {
            'BREACHED' => sla.where((s) => s['breached'] == true).toList(),
            'HIGH' => sla.where((s) => '${s['priority']}' == 'HIGH').toList(),
            'PAYOUTS' =>
              sla.where((s) => '${s['type']}' == 'Payout request').toList(),
            'DISPUTES' =>
              sla.where((s) => '${s['type']}' == 'Dispute').toList(),
            'BOOKINGS' =>
              sla.where((s) => '${s['type']}'.contains('booking')).toList(),
            _ => sla,
          };
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
            children: [
              PageHeader(
                title: 'Ops & exports',
                subtitle:
                    'Scorecards, SLA queue, CSV exports and dispatch timeout settings.',
                icon: Icons.insights_rounded,
                actions: [
                  IconButton.filledTonal(
                    tooltip: 'Refresh ops data',
                    onPressed: () => setState(() => _refreshTick++),
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (loading)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else ...[
                const SectionHeader(
                  title: 'Ops scorecards',
                  icon: Icons.dashboard_customize_rounded,
                ),
                const SizedBox(height: 8),
                ResponsiveGrid(
                  minItemWidth: 150,
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    StatCard(
                      label: 'Completion rate',
                      value: '${ops['completionRate'] ?? 0}%',
                      icon: Icons.task_alt_rounded,
                      color: ServiaTheme.success,
                      caption: '${ops['completedBookings'] ?? 0} completed',
                    ),
                    StatCard(
                      label: 'Cancellation rate',
                      value: '${ops['cancelRate'] ?? 0}%',
                      icon: Icons.cancel_outlined,
                      color: ServiaTheme.danger,
                      caption: '${ops['cancelledBookings'] ?? 0} cancelled',
                    ),
                    StatCard(
                      label: 'Avg booking value',
                      value: fmtMoney(
                          (ops['avgBookingValue'] as num?)?.toDouble() ?? 0),
                      icon: Icons.currency_rupee_rounded,
                      color: ServiaTheme.info,
                      caption:
                          'Revenue ${fmtMoney((ops['revenue'] as num?)?.toDouble() ?? 0)}',
                    ),
                    StatCard(
                      label: 'Repeat customers',
                      value: '${ops['repeatRate'] ?? 0}%',
                      icon: Icons.repeat_rounded,
                      color: ServiaTheme.teal,
                      caption:
                          '${ops['repeatCustomers'] ?? 0} of ${ops['customers'] ?? 0}',
                    ),
                    StatCard(
                      label: 'Dispute rate',
                      value: '${ops['disputeRate'] ?? 0}%',
                      icon: Icons.gavel_rounded,
                      color: ServiaTheme.coralDeep,
                      caption:
                          '${ops['openDisputes'] ?? 0} open / ${ops['totalDisputes'] ?? 0}',
                    ),
                    StatCard(
                      label: 'Payout liability',
                      value: fmtMoney(
                          (ops['payoutLiability'] as num?)?.toDouble() ?? 0),
                      icon: Icons.account_balance_wallet_outlined,
                      color: ServiaTheme.warning,
                      caption:
                          'Pending ${fmtMoney((ops['pendingPayoutAmount'] as num?)?.toDouble() ?? 0)}',
                    ),
                    StatCard(
                      label: 'Pending quotes',
                      value: '${ops['pendingQuotes'] ?? 0}',
                      icon: Icons.request_quote_outlined,
                      color: ServiaTheme.info,
                    ),
                    StatCard(
                      label: 'Timed-out offers',
                      value: '${ops['timedOutAssignments'] ?? 0}',
                      icon: Icons.timer_off_outlined,
                      color: ServiaTheme.warning,
                      caption: '${ops['unassignedBookings'] ?? 0} unassigned',
                    ),
                    StatCard(
                      label: 'Recurring / AMC',
                      value:
                          '${ops['activeRecurring'] ?? 0} / ${ops['activeAmc'] ?? 0}',
                      icon: Icons.event_repeat_rounded,
                      color: ServiaTheme.teal,
                      caption: 'Active plans / AMC',
                    ),
                    StatCard(
                      label: 'Open tickets',
                      value: '${ops['openTickets'] ?? 0}',
                      icon: Icons.support_agent_rounded,
                      color: ServiaTheme.info,
                      caption: '${ops['pendingKyc'] ?? 0} KYC pending',
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const SectionHeader(
                  title: 'CSV exports',
                  subtitle: 'Exports reflect the current local SQLite data',
                  icon: Icons.file_download_outlined,
                ),
                const SizedBox(height: 8),
                SoftCard(
                  padding: const EdgeInsets.all(12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _exportChip('Bookings', db.csvBookings),
                      _exportChip('Disputes', db.csvDisputes),
                      _exportChip('Payouts', db.csvPayouts),
                      _exportChip('Providers', db.csvProviderScorecards),
                      _exportChip('SLA queue', db.csvSlaQueue),
                      _exportChip('Ops scorecards', db.csvOpsScorecards),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const SectionHeader(
                  title: 'Dispatch settings',
                  subtitle:
                      'Accept timeout for job offers and the expiry sweep',
                  icon: Icons.local_shipping_outlined,
                ),
                const SizedBox(height: 8),
                SoftCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Provider accept timeout',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Decrease timeout',
                            onPressed: _timeout > 2
                                ? () => setState(() => _timeout--)
                                : null,
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          Text(
                            '$_timeout min',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Increase timeout',
                            onPressed: _timeout < 60
                                ? () => setState(() => _timeout++)
                                : null,
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                        ],
                      ),
                      Slider(
                        value: _timeout.toDouble().clamp(2, 60),
                        min: 2,
                        max: 60,
                        divisions: 58,
                        label: '$_timeout min',
                        onChanged: (v) => setState(() => _timeout = v.round()),
                      ),
                      Text(
                        'When a job is assigned, the provider has this long to accept before the offer expires and smart dispatch reassigns it to the next best provider (excluding the provider who timed out).',
                        style: TextStyle(
                          fontSize: 12,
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
                            onPressed: _savingTimeout ? null : _saveTimeout,
                            icon: const Icon(Icons.save_rounded, size: 17),
                            label: Text(
                              _savingTimeout
                                  ? 'Saving…'
                                  : 'Save timeout ($_timeout min)',
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _sweeping ? null : _sweepTimeouts,
                            icon:
                                const Icon(Icons.timer_off_outlined, size: 17),
                            label: Text(_sweeping
                                ? 'Processing…'
                                : 'Process expired offers'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SectionHeader(
                  title: 'SLA queue (${sla.length})',
                  subtitle:
                      'Unassigned bookings, stalled acceptances, pending payouts, quotes, disputes, refunds and tickets',
                  icon: Icons.rule_rounded,
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final f in const [
                        'ALL',
                        'BREACHED',
                        'HIGH',
                        'BOOKINGS',
                        'PAYOUTS',
                        'DISPUTES'
                      ]) ...[
                        ChoicePill(
                          label: f == 'ALL' ? 'All (${sla.length})' : f,
                          selected: _slaFilter == f,
                          onTap: () => setState(() => _slaFilter = f),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                if (slaFiltered.isEmpty)
                  const EmptyState(
                    icon: Icons.inbox_rounded,
                    title: 'SLA queue is clear',
                    subtitle:
                        'Nothing is waiting on a provider, customer or admin for this filter.',
                  )
                else
                  for (final item in slaFiltered)
                    Padding(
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
                                    '${item['title']}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                StatusBadge(
                                  item['breached'] == true
                                      ? 'CANCELLED'
                                      : '${item['priority']}',
                                  label: item['breached'] == true
                                      ? 'BREACHED'
                                      : '${item['priority']}',
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${item['type']} • ${item['reference']} • ${item['subtitle']}',
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Age ${(item['age_hours'] as num?)?.toStringAsFixed(1) ?? '0'}h • SLA ${item['sla_hours']}h • status ${item['status']}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            if (item['booking_id'] != null) ...[
                              const SizedBox(height: 6),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: OutlinedButton.icon(
                                  onPressed: () async {
                                    final b = await ref
                                        .read(dbProvider)
                                        .getBookingById(
                                            '${item['booking_id']}');
                                    if (b == null || !context.mounted) return;
                                    await showDispatchPreviewSheet(
                                      context,
                                      ref,
                                      booking: b,
                                      onChanged: () =>
                                          setState(() => _refreshTick++),
                                    );
                                    if (mounted) {
                                      setState(() => _refreshTick++);
                                    }
                                  },
                                  icon: const Icon(Icons.auto_fix_high_rounded,
                                      size: 15),
                                  label: const Text('Dispatch preview'),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                const SizedBox(height: 18),
                SectionHeader(
                  title: 'Provider scorecards (${providers.length})',
                  icon: Icons.engineering_rounded,
                ),
                const SizedBox(height: 8),
                if (providers.isEmpty)
                  const EmptyState(
                    icon: Icons.engineering_outlined,
                    title: 'No providers yet',
                    subtitle:
                        'Provider scorecards appear once provider accounts exist.',
                  )
                else
                  for (final p in providers)
                    Padding(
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
                                    '${p['full_name'] ?? 'Provider'}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                StatusBadge(
                                  '${p['verification_status'] ?? 'PENDING'}',
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '★ ${(p['rating'] as num?)?.toStringAsFixed(1) ?? '0.0'} • ${p['completed_jobs'] ?? 0} completed • ${p['active_jobs'] ?? 0} active • ${p['cancelled_jobs'] ?? 0} cancelled • ${p['timed_out'] ?? 0} timed out • ${p['disputes'] ?? 0} dispute(s)',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Net earned ${fmtMoney((p['net_earnings'] as num?)?.toDouble() ?? 0)} • Paid out ${fmtMoney((p['paid_out'] as num?)?.toDouble() ?? 0)} • Available ${fmtMoney((p['available_payout'] as num?)?.toDouble() ?? 0)}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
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

  Widget _exportChip(String label, Future<String> Function() builder) {
    final busy = _exporting != null;
    return OutlinedButton.icon(
      onPressed: busy ? null : () => _export(label, builder),
      icon: _exporting == label
          ? const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.table_view_rounded, size: 16),
      label: Text('$label CSV'),
    );
  }
}
