part of 'provider_portal.dart';

/// Provider payouts & statements section shown on the Earnings page.
class _ProviderPayoutSection extends ConsumerStatefulWidget {
  final int uid;
  final String providerName;
  const _ProviderPayoutSection({
    required this.uid,
    required this.providerName,
  });

  @override
  ConsumerState<_ProviderPayoutSection> createState() =>
      _ProviderPayoutSectionState();
}

class _ProviderPayoutSectionState
    extends ConsumerState<_ProviderPayoutSection> {
  Map<String, Object?>? _summary;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data =
          await ref.read(dbProvider).getProviderPayoutSummary(widget.uid);
      if (!mounted) return;
      setState(() {
        _summary = data;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Could not load payout summary: $e';
          _loading = false;
        });
      }
    }
  }

  Future<void> _requestPayout() async {
    final available = (_summary?['available'] as num?)?.toDouble() ?? 0;
    if (available < 1) {
      showServiaSnack(
        context,
        'No available balance to withdraw yet. Complete a job first.',
        error: true,
      );
      return;
    }
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: _PayoutRequestSheet(
          uid: widget.uid,
          available: available,
        ),
      ),
    );
    if (done == true) {
      if (!mounted) return;
      showServiaSnack(
        context,
        'Payout request submitted. An administrator will review it.',
      );
      await _load();
    }
  }

  Future<void> _openStatement() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.86,
        child: _ProviderStatementSheet(
          uid: widget.uid,
          providerName: widget.providerName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final summary = _summary;
    final available = (summary?['available'] as num?)?.toDouble() ?? 0;
    final pending = (summary?['pending'] as num?)?.toDouble() ?? 0;
    final paid = (summary?['paid'] as num?)?.toDouble() ?? 0;
    final requests =
        (summary?['requests'] as List?)?.cast<Map<String, Object?>>() ??
            const <Map<String, Object?>>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Payouts & statements',
          subtitle: 'Available balance, withdrawal requests and statements',
          icon: Icons.account_balance_wallet_rounded,
          actionLabel: _loading ? null : 'Refresh',
          onAction: _loading ? null : _load,
        ),
        const SizedBox(height: 8),
        if (_loading && summary == null)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          InfoBanner(
            icon: Icons.error_outline_rounded,
            title: 'Payout summary unavailable',
            message: _error!,
            color: ServiaTheme.danger,
            actionLabel: 'Retry',
            onAction: _load,
          )
        else ...[
          SoftCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ResponsiveGrid(
                  minItemWidth: 120,
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _payoutStat(
                      context,
                      'Available to withdraw',
                      fmtMoney(available),
                      Icons.savings_rounded,
                      ServiaTheme.teal,
                    ),
                    _payoutStat(
                      context,
                      'Pending / approved',
                      fmtMoney(pending),
                      Icons.hourglass_top_rounded,
                      ServiaTheme.warning,
                    ),
                    _payoutStat(
                      context,
                      'Paid out',
                      fmtMoney(paid),
                      Icons.verified_rounded,
                      ServiaTheme.success,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: _requestPayout,
                      icon: const Icon(Icons.payments_outlined, size: 18),
                      label: const Text('Request payout'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _openStatement,
                      icon: const Icon(Icons.receipt_long_rounded, size: 18),
                      label: const Text('Statement'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Available balance excludes amounts already reserved by pending or approved payout requests. Payouts are simulated in this demo — no real bank transfer happens.',
                  style:
                      TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          if (requests.isNotEmpty) ...[
            const SizedBox(height: 14),
            SectionHeader(
              title: 'Payout requests (${requests.length})',
              icon: Icons.history_toggle_off_rounded,
            ),
            const SizedBox(height: 8),
            for (final r in requests)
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
                              fmtMoney((r['amount'] as num?)?.toDouble() ?? 0),
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 15.5,
                              ),
                            ),
                          ),
                          StatusBadge('${r['status'] ?? 'PENDING'}'),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Requested ${fmtDate('${r['requested_at']}')}'
                        '${'${r['paid_at'] ?? ''}'.isNotEmpty ? ' • Paid ${fmtDate('${r['paid_at']}')}' : ''}'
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
                            'Your note: ${r['note']}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      if ('${r['admin_note'] ?? ''}'.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Admin note: ${r['admin_note']}',
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ],
    );
  }

  Widget _payoutStat(
    BuildContext context,
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 16.5,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _PayoutRequestSheet extends ConsumerStatefulWidget {
  final int uid;
  final double available;
  const _PayoutRequestSheet({required this.uid, required this.available});

  @override
  ConsumerState<_PayoutRequestSheet> createState() =>
      _PayoutRequestSheetState();
}

class _PayoutRequestSheetState extends ConsumerState<_PayoutRequestSheet> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _amount.text = widget.available.toStringAsFixed(2);
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final amount = double.tryParse(_amount.text.trim()) ?? 0;
    setState(() {
      _saving = true;
      _error = null;
    });
    final err = await ref.read(dbProvider).requestPayout(
          providerUserId: widget.uid,
          amount: amount,
          note: _note.text,
        );
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _saving = false;
        _error = err;
      });
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Request payout',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
            ),
            const SizedBox(height: 2),
            Text(
              'Available balance ${fmtMoney(widget.available)}. Minimum request ₹1.',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amount,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Amount (₹)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _note,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Note for admin (optional)',
                hintText: 'e.g. Weekly withdrawal',
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    color: ServiaTheme.danger,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: _saving ? null : _submit,
                    icon: const Icon(Icons.check_rounded, size: 17),
                    label: Text(_saving ? 'Submitting…' : 'Submit request'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ProviderStatementSheet extends ConsumerStatefulWidget {
  final int uid;
  final String providerName;
  const _ProviderStatementSheet({
    required this.uid,
    required this.providerName,
  });

  @override
  ConsumerState<_ProviderStatementSheet> createState() =>
      _ProviderStatementSheetState();
}

class _ProviderStatementSheetState
    extends ConsumerState<_ProviderStatementSheet> {
  String _range = 'ALL';
  DateTimeRange? _custom;
  Map<String, Object?>? _statement;
  bool _loading = true;
  bool _exporting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  DateTimeRange? get _effectiveRange {
    final now = DateTime.now();
    switch (_range) {
      case '30D':
        return DateTimeRange(
          start: DateTime(now.year, now.month, now.day)
              .subtract(const Duration(days: 29)),
          end: now,
        );
      case 'MONTH':
        return DateTimeRange(
          start: DateTime(now.year, now.month, 1),
          end: now,
        );
      case 'CUSTOM':
        return _custom;
      default:
        return null;
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final range = _effectiveRange;
      final data = await ref.read(dbProvider).getProviderStatement(
            widget.uid,
            from: range?.start,
            to: range?.end,
          );
      if (!mounted) return;
      setState(() {
        _statement = data;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Could not build statement: $e';
          _loading = false;
        });
      }
    }
  }

  Future<void> _pickCustom() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: _custom ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 29)),
            end: now,
          ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _range = 'CUSTOM';
      _custom = picked;
    });
    await _load();
  }

  String _rangeLabel() {
    final range = _effectiveRange;
    String d(DateTime t) =>
        '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
    if (range == null) return 'All time';
    return '${d(range.start)} to ${d(range.end)}';
  }

  Future<void> _downloadPdf() async {
    final s = _statement;
    if (s == null || _exporting) return;
    setState(() => _exporting = true);
    try {
      final doc = await PdfService.payoutStatement(
        s,
        widget.providerName,
        from: s['from'] as String?,
        to: s['to'] as String?,
      );
      await PdfService.sharePdf('servia-payout-statement.pdf', doc);
    } catch (e) {
      if (mounted) {
        showServiaSnack(context, 'Could not create statement PDF: $e',
            error: true);
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _shareCsv() async {
    final s = _statement;
    if (s == null || _exporting) return;
    setState(() => _exporting = true);
    try {
      final earnings =
          (s['earnings'] as List?)?.cast<Map<String, Object?>>() ?? const [];
      final payouts =
          (s['payouts'] as List?)?.cast<Map<String, Object?>>() ?? const [];
      final lines = <String>[
        csvRow(['Servia provider payout statement (DEMO)']),
        csvRow(['Provider', widget.providerName]),
        csvRow(['Period', _rangeLabel()]),
        csvRow(['Gross earned', s['gross']]),
        csvRow(['Platform commission', s['commission']]),
        csvRow(['Net earned', s['net']]),
        csvRow(['Available balance', s['available']]),
        csvRow(['Pending payouts', s['pending']]),
        csvRow(['Paid out', s['paid']]),
        '',
        csvRow([
          'Earnings date',
          'Booking',
          'Service',
          'Gross',
          'Commission',
          'Net',
          'Status'
        ]),
        for (final e in earnings)
          csvRow([
            '${e['created_at'] ?? ''}',
            '${e['booking_number'] ?? e['booking_id'] ?? ''}',
            '${e['service_name'] ?? ''}',
            e['amount'],
            e['commission_amount'],
            e['net_amount'],
            '${e['status'] ?? 'EARNED'}',
          ]),
        '',
        csvRow([
          'Payout requested',
          'Amount',
          'Status',
          'Reference',
          'Paid at',
          'Note'
        ]),
        for (final p in payouts)
          csvRow([
            '${p['requested_at'] ?? ''}',
            p['amount'],
            '${p['status'] ?? ''}',
            '${p['payout_ref'] ?? ''}',
            '${p['paid_at'] ?? ''}',
            '${p['admin_note'] ?? p['note'] ?? ''}',
          ]),
      ];
      final msg = await shareCsvText(
        'servia-payout-statement.csv',
        lines.join('\n'),
      );
      if (mounted) showServiaSnack(context, msg);
    } catch (e) {
      if (mounted) {
        showServiaSnack(context, 'Could not export CSV: $e', error: true);
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = _statement;
    final earnings =
        (s?['earnings'] as List?)?.cast<Map<String, Object?>>() ?? const [];
    final payouts =
        (s?['payouts'] as List?)?.cast<Map<String, Object?>>() ?? const [];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Payout statement',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
                ),
              ),
              IconButton(
                tooltip: 'Reload statement',
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          Text(
            '${widget.providerName} • ${_rangeLabel()}',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ChoicePill(
                label: 'All time',
                selected: _range == 'ALL',
                onTap: () {
                  setState(() => _range = 'ALL');
                  _load();
                },
              ),
              ChoicePill(
                label: 'Last 30 days',
                selected: _range == '30D',
                onTap: () {
                  setState(() => _range = '30D');
                  _load();
                },
              ),
              ChoicePill(
                label: 'This month',
                selected: _range == 'MONTH',
                onTap: () {
                  setState(() => _range = 'MONTH');
                  _load();
                },
              ),
              ChoicePill(
                label: _custom == null ? 'Custom range' : 'Change range',
                selected: _range == 'CUSTOM',
                onTap: _pickCustom,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null || s == null
                    ? EmptyState(
                        icon: Icons.receipt_long_outlined,
                        title: 'Statement unavailable',
                        subtitle: _error ?? 'Nothing to show for this period.',
                      )
                    : ListView(
                        children: [
                          ResponsiveGrid(
                            minItemWidth: 120,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _statementStat(context, 'Gross', s['gross']),
                              _statementStat(
                                  context, 'Commission', s['commission']),
                              _statementStat(context, 'Net', s['net']),
                              _statementStat(
                                  context, 'Available', s['available']),
                              _statementStat(context, 'Pending', s['pending']),
                              _statementStat(context, 'Paid out', s['paid']),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Earnings (${earnings.length})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 6),
                          if (earnings.isEmpty)
                            Text(
                              'No earnings in this period.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            )
                          else
                            for (final e in earnings)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: SoftCard(
                                  padding: const EdgeInsets.all(11),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${e['service_name'] ?? 'Service'} • #${e['booking_number'] ?? shortId('${e['booking_id'] ?? ''}')}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13,
                                              ),
                                            ),
                                            Text(
                                              '${fmtDateShort('${e['created_at']}')} • Gross ${fmtMoney((e['amount'] as num?)?.toDouble() ?? 0)} • Fee ${fmtMoney((e['commission_amount'] as num?)?.toDouble() ?? 0)}',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: scheme.onSurfaceVariant,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        fmtMoney((e['net_amount'] as num?)
                                                ?.toDouble() ??
                                            0),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                          color: ServiaTheme.success,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          const SizedBox(height: 10),
                          Text(
                            'Payout requests (${payouts.length})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 6),
                          if (payouts.isEmpty)
                            Text(
                              'No payout requests in this period.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            )
                          else
                            for (final p in payouts)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: SoftCard(
                                  padding: const EdgeInsets.all(11),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              fmtMoney((p['amount'] as num?)
                                                      ?.toDouble() ??
                                                  0),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w900,
                                                fontSize: 13.5,
                                              ),
                                            ),
                                            Text(
                                              'Requested ${fmtDateShort('${p['requested_at']}')}'
                                              '${'${p['payout_ref'] ?? ''}'.isNotEmpty ? ' • ${p['payout_ref']}' : ''}'
                                              '${'${p['admin_note'] ?? ''}'.isNotEmpty ? ' • ${p['admin_note']}' : ''}',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: scheme.onSurfaceVariant,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      StatusBadge(
                                          '${p['status'] ?? 'PENDING'}'),
                                    ],
                                  ),
                                ),
                              ),
                        ],
                      ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: (_exporting || s == null) ? null : _shareCsv,
                  icon: const Icon(Icons.table_view_rounded, size: 17),
                  label: const Text('CSV'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: (_exporting || s == null) ? null : _downloadPdf,
                  icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
                  label: const Text('Download PDF statement'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statementStat(BuildContext context, String label, Object? value) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              fmtMoney((value as num?)?.toDouble() ?? 0),
              style:
                  const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5),
            ),
          ),
        ],
      ),
    );
  }
}
