import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/local/servia_database.dart';
import '../providers/session_provider.dart';
import '../theme/servia_theme.dart';
import '../utils/formatters.dart';
import 'servia_ui.dart';

/// Shared growth-feature sheets used across the customer, provider and admin
/// portals: quotes / change orders, dispute centre, notification preferences
/// and the smarter-dispatch preview.

const kNotificationTypeLabels = <String, String>{
  'booking': 'Booking updates',
  'chat': 'Chat messages',
  'payment': 'Payments',
  'refund': 'Refunds',
  'support': 'Support tickets',
  'kyc': 'KYC & verification',
  'quote': 'Quotes & change orders',
  'dispute': 'Disputes',
  'payout': 'Payouts',
  'dispatch': 'Dispatch & job offers',
  'account': 'Account & security',
  'general': 'General notices',
};

const kNotificationTypeIcons = <String, IconData>{
  'booking': Icons.event_available_rounded,
  'chat': Icons.chat_bubble_outline_rounded,
  'payment': Icons.currency_rupee_rounded,
  'refund': Icons.currency_exchange_rounded,
  'support': Icons.support_agent_rounded,
  'kyc': Icons.verified_user_outlined,
  'quote': Icons.request_quote_outlined,
  'dispute': Icons.gavel_rounded,
  'payout': Icons.account_balance_wallet_outlined,
  'dispatch': Icons.local_shipping_outlined,
  'account': Icons.manage_accounts_outlined,
  'general': Icons.notifications_none_rounded,
};

const kDisputeCategories = <String>[
  'Service quality',
  'Damage',
  'Billing',
  'No-show / late',
  'Safety',
  'Other',
];

Future<T?> _showPanelSheet<T>(
  BuildContext context, {
  required Widget child,
  double heightFactor = 0.86,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(ctx).height * heightFactor,
        child: child,
      ),
    ),
  );
}

String _money(num? v) => '₹${(v ?? 0).toStringAsFixed(2)}';

// ---------------------------------------------------------------------------
// Notification preferences
// ---------------------------------------------------------------------------

Future<void> showNotificationPreferencesSheet(
    BuildContext context, WidgetRef ref) {
  return _showPanelSheet<void>(
    context,
    heightFactor: 0.8,
    child: const NotificationPreferencesPanel(),
  );
}

class NotificationPreferencesPanel extends ConsumerStatefulWidget {
  const NotificationPreferencesPanel({super.key});

  @override
  ConsumerState<NotificationPreferencesPanel> createState() =>
      _NotificationPreferencesPanelState();
}

class _NotificationPreferencesPanelState
    extends ConsumerState<NotificationPreferencesPanel> {
  Map<String, bool>? _prefs;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = ref.read(sessionProvider).userId;
    if (uid == null) {
      setState(() => _error = 'Sign in to manage notification preferences.');
      return;
    }
    try {
      final prefs = await ref.read(dbProvider).getNotificationPreferences(uid);
      if (!mounted) return;
      setState(() => _prefs = Map<String, bool>.from(prefs));
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not load preferences: $e');
    }
  }

  Future<void> _toggle(String type, bool value) async {
    final uid = ref.read(sessionProvider).userId;
    if (uid == null) return;
    setState(() {
      _saving = true;
      _prefs = {...?_prefs, type: value};
    });
    await ref
        .read(dbProvider)
        .setNotificationPreference(userId: uid, type: type, enabled: value);
    if (!mounted) return;
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Notification preferences',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
                ),
              ),
              if (_saving)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Choose which alerts are saved to your notification inbox. In-app only — no push or email is sent in this demo.',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: _error != null
                ? EmptyState(
                    icon: Icons.notifications_off_outlined,
                    title: 'Preferences unavailable',
                    subtitle: _error!,
                  )
                : _prefs == null
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                        children: [
                          for (final entry in kNotificationTypeLabels.entries)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: SoftCard(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 4),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: scheme.primary
                                            .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(
                                        kNotificationTypeIcons[entry.key] ??
                                            Icons.notifications_none_rounded,
                                        size: 18,
                                        color: scheme.primary,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        entry.value,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ),
                                    Switch(
                                      value: _prefs![entry.key] ?? true,
                                      onChanged: (v) => _toggle(entry.key, v),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Quotes & change orders
// ---------------------------------------------------------------------------

Future<void> showBookingQuotesSheet(
  BuildContext context,
  WidgetRef ref, {
  required Map<String, Object?> booking,
  required bool asProvider,
  VoidCallback? onChanged,
}) {
  return _showPanelSheet<void>(
    context,
    heightFactor: 0.86,
    child: BookingQuotesPanel(
      booking: booking,
      asProvider: asProvider,
      onChanged: onChanged,
    ),
  );
}

class BookingQuotesPanel extends ConsumerStatefulWidget {
  final Map<String, Object?> booking;
  final bool asProvider;
  final VoidCallback? onChanged;
  const BookingQuotesPanel({
    super.key,
    required this.booking,
    required this.asProvider,
    this.onChanged,
  });

  @override
  ConsumerState<BookingQuotesPanel> createState() => _BookingQuotesPanelState();
}

class _BookingQuotesPanelState extends ConsumerState<BookingQuotesPanel> {
  late Future<List<Map<String, Object?>>> _future;
  bool _busy = false;

  String get _bookingId => '${widget.booking['id']}';

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = ref.read(dbProvider).getBookingQuotes(_bookingId);
  }

  Future<void> _submitQuote() async {
    final saved = await _showPanelSheet<bool>(
      context,
      heightFactor: 0.9,
      child: _QuoteFormSheet(
        booking: widget.booking,
        providerUserId: ref.read(sessionProvider).userId!,
      ),
    );
    if (saved == true) {
      if (!mounted) return;
      showServiaSnack(context, 'Quote sent to the customer for approval.');
      setState(_reload);
      widget.onChanged?.call();
    }
  }

  Future<void> _withdraw(Map<String, Object?> q) async {
    if (_busy) return;
    setState(() => _busy = true);
    final err = await ref.read(dbProvider).withdrawBookingQuote(
          quoteId: '${q['id']}',
          providerUserId: ref.read(sessionProvider).userId!,
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _reload();
    });
    showServiaSnack(context, err ?? 'Quote withdrawn.', error: err != null);
    if (err == null) widget.onChanged?.call();
  }

  Future<void> _respond(Map<String, Object?> q, bool approve) async {
    if (_busy) return;
    final noteCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(approve ? 'Approve quote?' : 'Reject quote?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              approve
                  ? '"${q['title']}" will add ${_money((q['total_amount'] as num?)?.toDouble())} (incl. 18% tax) to your booking total.'
                  : 'The provider will be notified that "${q['title']}" was rejected.',
            ),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: approve
                    ? 'Note to provider (optional)'
                    : 'Reason (optional)',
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
            child: Text(approve ? 'Approve quote' : 'Reject quote'),
          ),
        ],
      ),
    );
    final note = noteCtrl.text.trim();
    noteCtrl.dispose();
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final err = await ref.read(dbProvider).respondToBookingQuote(
          quoteId: '${q['id']}',
          customerUserId: ref.read(sessionProvider).userId!,
          approve: approve,
          note: note.isEmpty ? null : note,
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _reload();
    });
    showServiaSnack(
      context,
      err ??
          (approve
              ? 'Quote approved. Booking total updated.'
              : 'Quote rejected.'),
      error: err != null,
    );
    if (err == null) widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final active = ['ASSIGNED', 'ACCEPTED', 'ARRIVED', 'IN_PROGRESS']
        .contains('${widget.booking['status']}');
    final canAdd = widget.asProvider && active;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.asProvider
                          ? 'Quotes & change orders'
                          : 'Quotes for approval',
                      style: const TextStyle(
                          fontWeight: FontWeight.w900, fontSize: 19),
                    ),
                    Text(
                      '${widget.booking['service_name']} • #${widget.booking['booking_number'] ?? shortId(_bookingId)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh quotes',
                onPressed: () => setState(_reload),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (canAdd)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _busy ? null : _submitQuote,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add quote / change order'),
                ),
              ),
            ),
          Expanded(
            child: FutureBuilder<List<Map<String, Object?>>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final quotes = snap.data ?? const <Map<String, Object?>>[];
                if (quotes.isEmpty) {
                  return EmptyState(
                    icon: Icons.request_quote_outlined,
                    title: 'No quotes yet',
                    subtitle: widget.asProvider
                        ? (active
                            ? 'Found extra work? Submit a quote with line items and the customer can approve it in the app.'
                            : 'Quotes can only be added while the job is active (assigned, accepted or in progress).')
                        : 'If your provider needs approval for extra parts or work, their quote will appear here for you to approve or reject.',
                  );
                }
                return ListView(
                  children: [
                    for (final q in quotes)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _QuoteCard(
                          quote: q,
                          asProvider: widget.asProvider,
                          busy: _busy,
                          onWithdraw: () => _withdraw(q),
                          onApprove: () => _respond(q, true),
                          onReject: () => _respond(q, false),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _QuoteCard extends StatelessWidget {
  final Map<String, Object?> quote;
  final bool asProvider;
  final bool busy;
  final VoidCallback onWithdraw;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  const _QuoteCard({
    required this.quote,
    required this.asProvider,
    required this.busy,
    required this.onWithdraw,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = '${quote['status'] ?? 'PENDING'}';
    final items = (quote['items'] as List?)?.cast<Map<String, Object?>>() ??
        const <Map<String, Object?>>[];
    final testProviderNote =
        asProvider ? '' : '${quote['response_note'] ?? ''}';
    return SoftCard(
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${quote['title']}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 14.5),
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(
                status,
                label: status.replaceAll('_', ' '),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '${asProvider ? 'For ${quote['customer_name'] ?? 'customer'}' : 'From ${quote['provider_name'] ?? 'provider'}'} • ${fmtDate('${quote['created_at']}')}',
            style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
          ),
          if ('${quote['note'] ?? ''}'.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('${quote['note']}', style: const TextStyle(fontSize: 12.5)),
          ],
          const SizedBox(height: 8),
          for (final it in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${it['description']}  ×${(it['quantity'] as num?)?.toStringAsFixed((it['quantity'] as num?)?.toDouble() == ((it['quantity'] as num?)?.toInt() ?? -1).toDouble() ? 0 : 1) ?? '1'}',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                  Text(
                    _money((it['amount'] as num?)?.toDouble()),
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          const Divider(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Subtotal ${_money((quote['subtotal'] as num?)?.toDouble())} • Tax 18% ${_money((quote['tax_amount'] as num?)?.toDouble())}',
                  style:
                      TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
                ),
              ),
              Text(
                _money((quote['total_amount'] as num?)?.toDouble()),
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                  color: scheme.primary,
                ),
              ),
            ],
          ),
          if (testProviderNote.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Customer note: ${testProviderNote.trim()}',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
          if (status == 'APPROVED') ...[
            const SizedBox(height: 6),
            Text(
              'Approved and added to the booking total${'${quote['responded_at'] ?? ''}'.isEmpty ? '' : ' on ${fmtDateShort('${quote['responded_at']}')}'}.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: ServiaTheme.success,
              ),
            ),
          ],
          if (status == 'PENDING') ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (asProvider)
                  OutlinedButton.icon(
                    onPressed: busy ? null : onWithdraw,
                    icon: const Icon(Icons.undo_rounded, size: 16),
                    label: const Text('Withdraw quote'),
                  )
                else ...[
                  ElevatedButton.icon(
                    onPressed: busy ? null : onApprove,
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: const Text('Approve quote'),
                  ),
                  OutlinedButton.icon(
                    onPressed: busy ? null : onReject,
                    icon: const Icon(Icons.close_rounded, size: 16),
                    label: const Text('Reject'),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _QuoteLine {
  final TextEditingController description = TextEditingController();
  final TextEditingController quantity = TextEditingController(text: '1');
  final TextEditingController price = TextEditingController();
  void dispose() {
    description.dispose();
    quantity.dispose();
    price.dispose();
  }
}

class _QuoteFormSheet extends ConsumerStatefulWidget {
  final Map<String, Object?> booking;
  final int providerUserId;
  const _QuoteFormSheet({
    required this.booking,
    required this.providerUserId,
  });

  @override
  ConsumerState<_QuoteFormSheet> createState() => _QuoteFormSheetState();
}

class _QuoteFormSheetState extends ConsumerState<_QuoteFormSheet> {
  final _title = TextEditingController();
  final _note = TextEditingController();
  final List<_QuoteLine> _lines = [_QuoteLine()];
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  double get _subtotal => _lines.fold<double>(0, (sum, l) {
        final qty = double.tryParse(l.quantity.text.trim()) ?? 0;
        final price = double.tryParse(l.price.text.trim()) ?? 0;
        return sum + (qty <= 0 || price < 0 ? 0 : qty * price);
      });

  Future<void> _submit() async {
    if (_saving) return;
    final items = _lines
        .where((l) =>
            l.description.text.trim().isNotEmpty ||
            l.price.text.trim().isNotEmpty)
        .map((l) => <String, Object?>{
              'description': l.description.text.trim(),
              'quantity': double.tryParse(l.quantity.text.trim()) ?? 1,
              'unit_price': double.tryParse(l.price.text.trim()) ?? 0,
            })
        .toList();
    setState(() {
      _saving = true;
      _error = null;
    });
    final err = await ref.read(dbProvider).submitBookingQuote(
          bookingId: '${widget.booking['id']}',
          providerUserId: widget.providerUserId,
          title: _title.text,
          note: _note.text,
          items: items,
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
    final subtotal = _subtotal;
    final tax = subtotal * 0.18;
    final total = subtotal + tax;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'New quote / change order',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
          ),
          Text(
            '${widget.booking['service_name']} • #${widget.booking['booking_number'] ?? shortId('${widget.booking['id']}')}. The customer must approve before the booking total changes.',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView(
              children: [
                TextField(
                  controller: _title,
                  decoration: const InputDecoration(
                    labelText: 'Quote title',
                    hintText: 'e.g. Gas refill + valve replacement',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _note,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Note for customer (optional)',
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Line items',
                        style: TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 14),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => setState(() => _lines.add(_QuoteLine())),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('Add item'),
                    ),
                  ],
                ),
                for (var i = 0; i < _lines.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SoftCard(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _lines[i].description,
                                  decoration: InputDecoration(
                                    labelText: 'Item ${i + 1} description',
                                    isDense: true,
                                  ),
                                ),
                              ),
                              if (_lines.length > 1)
                                IconButton(
                                  tooltip: 'Remove item',
                                  onPressed: () => setState(() {
                                    _lines.removeAt(i).dispose();
                                  }),
                                  icon: const Icon(Icons.delete_outline_rounded,
                                      size: 20),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              SizedBox(
                                width: 86,
                                child: TextField(
                                  controller: _lines[i].quantity,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                          decimal: true),
                                  onChanged: (_) => setState(() {}),
                                  decoration: const InputDecoration(
                                    labelText: 'Qty',
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _lines[i].price,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                          decimal: true),
                                  onChanged: (_) => setState(() {}),
                                  decoration: const InputDecoration(
                                    labelText: 'Unit price (₹)',
                                    isDense: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 4),
                SoftCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      _totalRow('Subtotal', _money(subtotal), scheme),
                      _totalRow('Tax (18%)', _money(tax), scheme),
                      const Divider(height: 12),
                      _totalRow(
                        'Customer pays',
                        _money(total),
                        scheme,
                        bold: true,
                      ),
                    ],
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _error!,
                      style: const TextStyle(
                          color: ServiaTheme.danger,
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                const SizedBox(height: 10),
              ],
            ),
          ),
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
                  icon: const Icon(Icons.send_rounded, size: 17),
                  label: Text(_saving ? 'Sending…' : 'Send quote'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _totalRow(String label, String value, ColorScheme scheme,
      {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: TextStyle(
                    fontSize: 12.5,
                    color: bold ? scheme.onSurface : scheme.onSurfaceVariant)),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w900 : FontWeight.w600,
              fontSize: bold ? 15 : 12.5,
              color: bold ? scheme.primary : scheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Dispute centre
// ---------------------------------------------------------------------------

Future<void> showDisputeRoomSheet(
  BuildContext context,
  WidgetRef ref, {
  required String disputeId,
  required String role,
  VoidCallback? onChanged,
}) {
  return _showPanelSheet<void>(
    context,
    heightFactor: 0.9,
    child: DisputeRoomPanel(
      disputeId: disputeId,
      role: role,
      onChanged: onChanged,
    ),
  );
}

Future<void> showRaiseDisputeSheet(
  BuildContext context,
  WidgetRef ref, {
  required Map<String, Object?> booking,
  VoidCallback? onChanged,
}) {
  return _showPanelSheet<void>(
    context,
    heightFactor: 0.9,
    child: RaiseDisputeSheet(booking: booking, onChanged: onChanged),
  );
}

Future<void> showDisputeListSheet(
  BuildContext context,
  WidgetRef ref, {
  required String role,
  VoidCallback? onChanged,
}) {
  return _showPanelSheet<void>(
    context,
    heightFactor: 0.86,
    child: DisputeListPanel(role: role, onChanged: onChanged),
  );
}

class DisputeListPanel extends ConsumerStatefulWidget {
  final String role;
  final VoidCallback? onChanged;
  const DisputeListPanel({super.key, required this.role, this.onChanged});

  @override
  ConsumerState<DisputeListPanel> createState() => _DisputeListPanelState();
}

class _DisputeListPanelState extends ConsumerState<DisputeListPanel> {
  late Future<List<Map<String, Object?>>> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    final uid = ref.read(sessionProvider).userId ?? 0;
    final db = ref.read(dbProvider);
    _future = db.getDisputes(
      customerUserId: widget.role == 'customer' ? uid : null,
      providerUserId: widget.role == 'provider' ? uid : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Disputes',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
                ),
              ),
              IconButton(
                tooltip: 'Refresh disputes',
                onPressed: () => setState(_reload),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          Text(
            widget.role == 'provider'
                ? 'Disputes raised by customers on your jobs. Reply with what happened so support can resolve it.'
                : 'Track disputes raised on your bookings and chat with support.',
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
                final list = snap.data ?? const <Map<String, Object?>>[];
                if (list.isEmpty) {
                  return EmptyState(
                    icon: Icons.gavel_rounded,
                    title: 'No disputes',
                    subtitle: widget.role == 'customer'
                        ? 'If something goes wrong with a booking, open it from My bookings and tap Raise dispute.'
                        : 'There are no disputes on your jobs right now.',
                  );
                }
                return ListView(
                  children: [
                    for (final d in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: SoftCard(
                          padding: const EdgeInsets.all(12),
                          onTap: () async {
                            await showDisputeRoomSheet(
                              context,
                              ref,
                              disputeId: '${d['id']}',
                              role: widget.role,
                              onChanged: widget.onChanged,
                            );
                            if (mounted) setState(_reload);
                          },
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${d['title']}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${d['booking_number'] ?? ''} • ${d['service_name'] ?? ''} • ${d['category']}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 11.5,
                                          color: scheme.onSurfaceVariant),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${d['message_count'] ?? 0} message(s) • ${fmtDateShort('${d['created_at']}')}'
                                      '${d['resolution_type'] != null && '${d['resolution_type']}'.isNotEmpty ? ' • ${'${d['resolution_type']}'.replaceAll('_', ' ')}${(d['resolution_amount'] as num? ?? 0) > 0 ? ' ${_money((d['resolution_amount'] as num?)?.toDouble())}' : ''}' : ''}',
                                      style: TextStyle(
                                          fontSize: 11,
                                          color: scheme.onSurfaceVariant),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              StatusBadge('${d['status']}'),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class RaiseDisputeSheet extends ConsumerStatefulWidget {
  final Map<String, Object?> booking;
  final VoidCallback? onChanged;
  const RaiseDisputeSheet({
    super.key,
    required this.booking,
    this.onChanged,
  });

  @override
  ConsumerState<RaiseDisputeSheet> createState() => _RaiseDisputeSheetState();
}

class _RaiseDisputeSheetState extends ConsumerState<RaiseDisputeSheet> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _evidence = TextEditingController();
  String _category = kDisputeCategories.first;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _evidence.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final err = await ref.read(dbProvider).raiseDispute(
          bookingId: '${widget.booking['id']}',
          customerUserId: ref.read(sessionProvider).userId!,
          category: _category,
          title: _title.text,
          description: _description.text,
          evidencePath: _evidence.text,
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
    showServiaSnack(context,
        'Dispute raised. Support has been notified and can reply here.');
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Raise a dispute',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
          ),
          Text(
            '${widget.booking['service_name']} • #${widget.booking['booking_number'] ?? shortId('${widget.booking['id']}')}. Support reviews every dispute; approved refunds or wallet credits are simulated.',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView(
              children: [
                Text('Category',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurfaceVariant)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final c in kDisputeCategories)
                      ChoicePill(
                        label: c,
                        selected: _category == c,
                        onTap: () => setState(() => _category = c),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _title,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'Short title',
                    hintText: 'e.g. AC stopped cooling after service',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _description,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'What happened?',
                    hintText: 'Describe the issue in at least 10 characters',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _evidence,
                  decoration: const InputDecoration(
                    labelText: 'Evidence reference (optional)',
                    hintText:
                        'Photo note path or reference, e.g. photo-note-1.jpg',
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _error!,
                      style: const TextStyle(
                          color: ServiaTheme.danger,
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                const SizedBox(height: 10),
              ],
            ),
          ),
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
                  icon: const Icon(Icons.gavel_rounded, size: 17),
                  label: Text(_saving ? 'Raising…' : 'Raise dispute'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class DisputeRoomPanel extends ConsumerStatefulWidget {
  final String disputeId;
  final String role;
  final VoidCallback? onChanged;
  const DisputeRoomPanel({
    super.key,
    required this.disputeId,
    required this.role,
    this.onChanged,
  });

  @override
  ConsumerState<DisputeRoomPanel> createState() => _DisputeRoomPanelState();
}

class _DisputeRoomPanelState extends ConsumerState<DisputeRoomPanel> {
  final _reply = TextEditingController();
  Map<String, Object?>? _dispute;
  List<Map<String, Object?>> _messages = [];
  bool _loading = true;
  bool _sending = false;
  bool _actionBusy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final db = ref.read(dbProvider);
    try {
      final d = await db.getDisputeById(widget.disputeId);
      final msgs = await db.getDisputeMessages(widget.disputeId);
      if (!mounted) return;
      setState(() {
        _dispute = d;
        _messages = msgs;
        _loading = false;
        _error = d == null ? 'Dispute not found.' : null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load dispute: $e';
        });
      }
    }
  }

  Future<void> _replySend() async {
    final text = _reply.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final uid = ref.read(sessionProvider).userId!;
    final err = await ref.read(dbProvider).addDisputeMessage(
          disputeId: widget.disputeId,
          senderUserId: uid,
          senderRole: widget.role,
          message: text,
        );
    if (!mounted) return;
    setState(() => _sending = false);
    if (err != null) {
      showServiaSnack(context, err, error: true);
      return;
    }
    _reply.clear();
    await _load();
    widget.onChanged?.call();
  }

  Future<void> _setStatus(String status) async {
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    final err = await ref.read(dbProvider).updateDisputeStatus(
          disputeId: widget.disputeId,
          adminUserId: ref.read(sessionProvider).userId!,
          status: status,
        );
    if (!mounted) return;
    setState(() => _actionBusy = false);
    showServiaSnack(
      context,
      err ??
          (status == 'UNDER_REVIEW'
              ? 'Dispute moved to under review.'
              : 'Dispute reopened.'),
      error: err != null,
    );
    await _load();
    widget.onChanged?.call();
  }

  Future<void> _resolve() async {
    final d = _dispute;
    if (d == null || _actionBusy) return;
    final result = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (ctx) => _ResolveDisputeDialog(dispute: d),
    );
    if (result == null || !mounted) return;
    setState(() => _actionBusy = true);
    final err = await ref.read(dbProvider).resolveDispute(
          disputeId: widget.disputeId,
          adminUserId: ref.read(sessionProvider).userId!,
          resolutionType: '${result['type']}',
          amount: (result['amount'] as num?)?.toDouble() ?? 0,
          note: '${result['note']}',
        );
    if (!mounted) return;
    setState(() => _actionBusy = false);
    showServiaSnack(
      context,
      err ?? 'Dispute resolved. The customer and provider were notified.',
      error: err != null,
    );
    await _load();
    widget.onChanged?.call();
  }

  Future<void> _reject() async {
    if (_actionBusy) return;
    final noteCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Close dispute without refund?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
                'The dispute will be closed with no monetary action and both sides notified.'),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtrl,
              maxLines: 2,
              decoration:
                  const InputDecoration(labelText: 'Decision note (required)'),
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
            child: const Text('Close dispute'),
          ),
        ],
      ),
    );
    final note = noteCtrl.text.trim();
    noteCtrl.dispose();
    if (ok != true || !mounted) return;
    setState(() => _actionBusy = true);
    final err = await ref.read(dbProvider).rejectDispute(
          disputeId: widget.disputeId,
          adminUserId: ref.read(sessionProvider).userId!,
          note: note,
        );
    if (!mounted) return;
    setState(() => _actionBusy = false);
    showServiaSnack(context, err ?? 'Dispute closed.', error: err != null);
    await _load();
    widget.onChanged?.call();
  }

  Future<void> _withdraw() async {
    if (_actionBusy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Withdraw dispute?'),
        content: const Text(
            'Support will stop reviewing this dispute. You can raise a new one later if needed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep dispute'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Withdraw'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _actionBusy = true);
    final err = await ref.read(dbProvider).withdrawDispute(
          disputeId: widget.disputeId,
          customerUserId: ref.read(sessionProvider).userId!,
        );
    if (!mounted) return;
    setState(() => _actionBusy = false);
    showServiaSnack(context, err ?? 'Dispute withdrawn.', error: err != null);
    await _load();
    widget.onChanged?.call();
  }

  IconData _roleIcon(String role) => switch (role) {
        'admin' => Icons.support_agent_rounded,
        'provider' => Icons.engineering_rounded,
        'customer' => Icons.person_rounded,
        _ => Icons.info_outline_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final d = _dispute;
    final uid = ref.read(sessionProvider).userId ?? 0;
    final status = '${d?['status'] ?? ''}';
    final open = ['OPEN', 'UNDER_REVIEW'].contains(status);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  d == null ? 'Dispute' : '${d['title']}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 18),
                ),
              ),
              const SizedBox(width: 8),
              if (d != null) StatusBadge(status),
            ],
          ),
          if (d != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '${d['category']} • ${d['booking_number'] ?? ''} • ${d['service_name'] ?? ''} • raised ${fmtDateShort('${d['created_at']}')}',
                style:
                    TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
              ),
            ),
          const SizedBox(height: 8),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null || d == null
                    ? EmptyState(
                        icon: Icons.gavel_rounded,
                        title: 'Dispute unavailable',
                        subtitle: _error ?? 'Dispute not found.',
                      )
                    : ListView(
                        children: [
                          SoftCard(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Issue reported',
                                    style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: scheme.onSurfaceVariant)),
                                const SizedBox(height: 3),
                                Text('${d['description']}',
                                    style: const TextStyle(
                                        fontSize: 13, height: 1.4)),
                                if ('${d['evidence_path'] ?? ''}'
                                    .trim()
                                    .isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.attachment_rounded,
                                            size: 15),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            'Evidence: ${d['evidence_path']}',
                                            style: TextStyle(
                                                fontSize: 11.5,
                                                color: scheme.onSurfaceVariant),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                if (!open &&
                                    '${d['resolution_note'] ?? ''}'
                                        .trim()
                                        .isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(9),
                                      decoration: BoxDecoration(
                                        color: status == 'RESOLVED'
                                            ? ServiaTheme.success
                                                .withValues(alpha: 0.1)
                                            : scheme.surfaceContainerHigh,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        status == 'RESOLVED' &&
                                                (d['resolution_amount']
                                                            as num? ??
                                                        0) >
                                                    0
                                            ? 'Resolution: ${'${d['resolution_type'] ?? ''}'.replaceAll('_', ' ')} ${_money((d['resolution_amount'] as num?)?.toDouble())} — ${d['resolution_note']}'
                                            : 'Resolution: ${d['resolution_note'] ?? status.replaceAll('_', ' ')}',
                                        style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            height: 1.35),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (open && widget.role == 'admin')
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  if (status == 'OPEN')
                                    ElevatedButton.icon(
                                      onPressed: _actionBusy
                                          ? null
                                          : () => _setStatus('UNDER_REVIEW'),
                                      icon: const Icon(
                                          Icons.visibility_outlined,
                                          size: 16),
                                      label: const Text('Start review'),
                                    )
                                  else
                                    OutlinedButton.icon(
                                      onPressed: _actionBusy
                                          ? null
                                          : () => _setStatus('OPEN'),
                                      icon: const Icon(Icons.replay_rounded,
                                          size: 16),
                                      label: const Text('Reopen'),
                                    ),
                                  ElevatedButton.icon(
                                    onPressed: _actionBusy ? null : _resolve,
                                    icon: const Icon(Icons.task_alt_rounded,
                                        size: 16),
                                    label: const Text('Resolve with refund'),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: _actionBusy ? null : _reject,
                                    icon: const Icon(Icons.block_rounded,
                                        size: 16),
                                    label: const Text('Close, no action'),
                                  ),
                                ],
                              ),
                            ),
                          if (open && widget.role == 'customer')
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: OutlinedButton.icon(
                                onPressed: _actionBusy ? null : _withdraw,
                                icon: const Icon(Icons.undo_rounded, size: 16),
                                label: const Text('Withdraw dispute'),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              'Conversation (${_messages.length})',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w900, fontSize: 13.5),
                            ),
                          ),
                          for (final m in _messages)
                            _messageBubble(m, uid, scheme),
                        ],
                      ),
          ),
          if (d != null && open) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _reply,
                    minLines: 1,
                    maxLines: 3,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _replySend(),
                    decoration: const InputDecoration(
                      hintText: 'Write a reply…',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Send reply',
                  onPressed: _sending ? null : _replySend,
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _messageBubble(Map<String, Object?> m, int uid, ColorScheme scheme) {
    final role = '${m['sender_role'] ?? 'system'}';
    if (role == 'system') {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '${m['message']}',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
            ),
          ),
        ),
      );
    }
    final mine = (m['sender_user_id'] as num?)?.toInt() == uid;
    final label = switch (role) {
      'admin' => 'Support',
      'provider' => 'Provider',
      'customer' => 'Customer',
      _ => role,
    };
    final color = switch (role) {
      'admin' => scheme.primary,
      'provider' => ServiaTheme.coralDeep,
      _ => scheme.secondary,
    };
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.76,
        ),
        decoration: BoxDecoration(
          color: mine
              ? scheme.primary.withValues(alpha: 0.12)
              : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(14),
            topRight: const Radius.circular(14),
            bottomLeft: Radius.circular(mine ? 14 : 4),
            bottomRight: Radius.circular(mine ? 4 : 14),
          ),
        ),
        child: Column(
          crossAxisAlignment:
              mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_roleIcon(role), size: 12, color: color),
                const SizedBox(width: 4),
                Text(
                  '$label${mine ? ' (you)' : ''}${'${m['sender_name'] ?? ''}'.trim().isNotEmpty && role != 'admin' ? ' • ${m['sender_name']}' : ''}',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text('${m['message']}',
                style: const TextStyle(fontSize: 13, height: 1.35)),
            const SizedBox(height: 2),
            Text(
              fmtDate('${m['created_at']}'),
              style: TextStyle(fontSize: 9.5, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResolveDisputeDialog extends StatefulWidget {
  final Map<String, Object?> dispute;
  const _ResolveDisputeDialog({required this.dispute});

  @override
  State<_ResolveDisputeDialog> createState() => _ResolveDisputeDialogState();
}

class _ResolveDisputeDialogState extends State<_ResolveDisputeDialog> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String _type = 'REFUND';

  @override
  void initState() {
    super.initState();
    final total = (widget.dispute['booking_total'] as num?)?.toDouble() ?? 0;
    _amount.text = total > 0 ? total.toStringAsFixed(2) : '';
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final total = (widget.dispute['booking_total'] as num?)?.toDouble() ?? 0;
    return AlertDialog(
      title: const Text('Resolve dispute'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Booking total ${_money(total)}. Refunds use the original successful online payment when available, otherwise the amount is credited to the Servia wallet.',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final t in const [
                    ('REFUND', 'Refund'),
                    ('WALLET_CREDIT', 'Wallet credit'),
                    ('NO_ACTION', 'No action'),
                  ])
                    ChoicePill(
                      label: t.$2,
                      selected: _type == t.$1,
                      onTap: () => setState(() => _type = t.$1),
                    ),
                ],
              ),
              if (_type != 'NO_ACTION') ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _amount,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Resolution amount (₹)',
                  ),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: _note,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Resolution note (required)',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, {
            'type': _type,
            'amount': double.tryParse(_amount.text.trim()) ?? 0,
            'note': _note.text,
          }),
          child: const Text('Resolve'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Smarter dispatch preview (admin)
// ---------------------------------------------------------------------------

Future<void> showDispatchPreviewSheet(
  BuildContext context,
  WidgetRef ref, {
  required Map<String, Object?> booking,
  VoidCallback? onChanged,
}) {
  return _showPanelSheet<void>(
    context,
    heightFactor: 0.88,
    child: DispatchPreviewPanel(booking: booking, onChanged: onChanged),
  );
}

class DispatchPreviewPanel extends ConsumerStatefulWidget {
  final Map<String, Object?> booking;
  final VoidCallback? onChanged;
  const DispatchPreviewPanel({
    super.key,
    required this.booking,
    this.onChanged,
  });

  @override
  ConsumerState<DispatchPreviewPanel> createState() =>
      _DispatchPreviewPanelState();
}

class _DispatchPreviewPanelState extends ConsumerState<DispatchPreviewPanel> {
  late Future<Map<String, Object?>> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future =
        ref.read(dbProvider).simulateDispatchPreview('${widget.booking['id']}');
  }

  Future<void> _autoAssign() async {
    if (_busy) return;
    setState(() => _busy = true);
    final chosen = await ref
        .read(dbProvider)
        .autoAssignProvider('${widget.booking['id']}');
    if (!mounted) return;
    setState(() => _busy = false);
    showServiaSnack(
      context,
      chosen == null
          ? 'No eligible provider is online and approved right now.'
          : 'Assigned to ${chosen['full_name']} (match score ${(chosen['score'] as num?)?.toStringAsFixed(1) ?? '-'}, ETA ${chosen['eta_minutes'] ?? '-'} min).',
      error: chosen == null,
    );
    if (chosen != null) {
      widget.onChanged?.call();
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final booking = widget.booking;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Smart dispatch preview',
                      style:
                          TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
                    ),
                    Text(
                      '${booking['service_name']} • #${booking['booking_number'] ?? shortId('${booking['id']}')} • ${booking['scheduled_date']} ${booking['scheduled_slot']}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh candidates',
                onPressed: () => setState(_reload),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FutureBuilder<Map<String, Object?>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Expanded(
                    child: Center(child: CircularProgressIndicator()));
              }
              final data = snap.data ?? const <String, Object?>{};
              if (data['error'] != null) {
                return Expanded(
                  child: EmptyState(
                    icon: Icons.error_outline_rounded,
                    title: 'Preview unavailable',
                    subtitle: '${data['error']}',
                  ),
                );
              }
              final candidates =
                  (data['candidates'] as List?)?.cast<Map<String, Object?>>() ??
                      const <Map<String, Object?>>[];
              final km = (data['distance_km'] as num?)?.toDouble() ?? 0;
              final eta = (data['eta_minutes'] as num?)?.toInt() ?? 0;
              return Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Simulated trip for this address: ${km.toStringAsFixed(1)} km • ~$eta min ETA. Score = rating × 6 + skill match 40 + service area 15 − distance × 2 − workload × 6 − schedule clash 45.',
                      style: TextStyle(
                          fontSize: 11.5, color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: candidates.isEmpty
                          ? const EmptyState(
                              icon: Icons.person_search_rounded,
                              title: 'No provider accounts yet',
                              subtitle:
                                  'Create or approve a provider to see dispatch scoring.',
                            )
                          : ListView(
                              children: [
                                for (var i = 0; i < candidates.length; i++)
                                  _candidateCard(candidates[i], i + 1, context),
                              ],
                            ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _busy ? null : _autoAssign,
                        icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                        label: Text(_busy
                            ? 'Assigning…'
                            : 'Auto-assign the top-ranked provider'),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _candidateCard(
      Map<String, Object?> c, int rank, BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final eligible = c['eligible'] == true;
    final excluded = c['excluded'] == true;
    final picked = eligible && !excluded && rank == 1;
    final reasons =
        (c['reasons'] as List?)?.map((e) => '$e').toList() ?? const <String>[];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SoftCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 15,
                  backgroundColor:
                      picked ? scheme.primary : scheme.surfaceContainerHigh,
                  child: Text(
                    '$rank',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 12.5,
                      color: picked ? scheme.onPrimary : scheme.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${c['full_name']}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 14),
                      ),
                      Text(
                        '★ ${(c['rating'] as num?)?.toStringAsFixed(1) ?? '0.0'} • ${(c['distance_km'] as num?)?.toStringAsFixed(1) ?? '-'} km • ETA ${c['eta_minutes'] ?? '-'} min • ${c['workload'] ?? 0} active job(s)',
                        style: TextStyle(
                            fontSize: 11.5, color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      (c['score'] as num?)?.toStringAsFixed(1) ?? '-',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                        color: picked ? scheme.primary : scheme.onSurface,
                      ),
                    ),
                    Text(
                      picked
                          ? 'TOP MATCH'
                          : eligible && !excluded
                              ? 'ELIGIBLE'
                              : excluded
                                  ? 'EXCLUDED'
                                  : 'NOT ELIGIBLE',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: picked
                            ? scheme.primary
                            : eligible && !excluded
                                ? ServiaTheme.success
                                : scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (reasons.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final r in reasons)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: r.toLowerCase().contains('clash')
                            ? ServiaTheme.coralTint
                            : scheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        r,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: r.toLowerCase().contains('clash')
                              ? ServiaTheme.coralDeep
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
