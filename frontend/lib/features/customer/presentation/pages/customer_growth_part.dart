part of 'customer_portal.dart';

Map<String, Object?>? _firstWhereId(
  List<Map<String, Object?>> list,
  String? id,
) {
  for (final item in list) {
    if ('${item['id']}' == id) return item;
  }
  return null;
}

/// Opens the recurring bookings & AMC visits manager for a customer.
Future<void> showRecurringPlansSheet(
  BuildContext context, {
  required int uid,
  VoidCallback? onChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.88,
        child: _RecurringPlansPanel(uid: uid, onChanged: onChanged),
      ),
    ),
  );
}

class _RecurringPlansPanel extends ConsumerStatefulWidget {
  final int uid;
  final VoidCallback? onChanged;
  const _RecurringPlansPanel({required this.uid, this.onChanged});

  @override
  ConsumerState<_RecurringPlansPanel> createState() =>
      _RecurringPlansPanelState();
}

class _RecurringPlansPanelState extends ConsumerState<_RecurringPlansPanel> {
  late Future<List<Map<String, Object?>>> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = ref.read(dbProvider).getRecurringPlans(widget.uid);
  }

  Future<void> _generateDue() async {
    if (_busy) return;
    setState(() => _busy = true);
    final count = await ref
        .read(dbProvider)
        .generateDueRecurringBookings(customerUserId: widget.uid);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _reload();
    });
    showServiaSnack(
      context,
      count == 0
          ? 'No recurring visits are due right now.'
          : 'Generated $count recurring booking(s) from due visits.',
    );
    widget.onChanged?.call();
  }

  Future<void> _create() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.9,
          child: _CreateRecurringSheet(uid: widget.uid),
        ),
      ),
    );
    if (created == true) {
      if (!mounted) return;
      // Immediately materialise any visit that is already due (e.g. starts today).
      final generated = await ref
          .read(dbProvider)
          .generateDueRecurringBookings(customerUserId: widget.uid);
      if (!mounted) return;
      setState(_reload);
      showServiaSnack(
        context,
        generated > 0
            ? 'Recurring plan created. First booking generated — see My bookings.'
            : 'Recurring plan created.',
      );
      widget.onChanged?.call();
    }
  }

  Future<void> _skip(Map<String, Object?> plan) async {
    if (_busy) return;
    setState(() => _busy = true);
    final err = await ref.read(dbProvider).skipNextRecurringVisit(
          planId: '${plan['id']}',
          customerUserId: widget.uid,
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _reload();
    });
    showServiaSnack(
        context, err ?? 'Next visit skipped and schedule moved forward.',
        error: err != null);
    if (err == null) widget.onChanged?.call();
  }

  Future<void> _setStatus(Map<String, Object?> plan, String status) async {
    if (_busy) return;
    if (status == 'CANCELLED') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Cancel recurring plan?'),
          content: Text(
            '${plan['service_name']} (${plan['frequency']}) will stop generating bookings${'${plan['amc_subscription_id'] ?? ''}'.isNotEmpty ? ' and its linked AMC subscription will be cancelled' : ''}. Existing bookings are not affected.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep plan'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Cancel plan'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _busy = true);
    final err = await ref.read(dbProvider).setRecurringPlanStatus(
          planId: '${plan['id']}',
          customerUserId: widget.uid,
          status: status,
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _reload();
    });
    showServiaSnack(
      context,
      err ??
          (status == 'PAUSED'
              ? 'Plan paused.'
              : status == 'ACTIVE'
                  ? 'Plan resumed.'
                  : 'Plan cancelled.'),
      error: err != null,
    );
    if (err == null) widget.onChanged?.call();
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
                  'Recurring bookings',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
                ),
              ),
              IconButton(
                tooltip: 'Refresh plans',
                onPressed: _busy ? null : () => setState(_reload),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          Text(
            'Set up weekly or monthly visits (linked to AMC plans too). Servia creates real bookings automatically when a visit is due.',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: _create,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('New recurring plan'),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _generateDue,
                icon: const Icon(Icons.event_repeat_rounded, size: 17),
                label: const Text('Generate due visits'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: FutureBuilder<List<Map<String, Object?>>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final plans = snap.data ?? const <Map<String, Object?>>[];
                if (plans.isEmpty) {
                  return const EmptyState(
                    icon: Icons.event_repeat_rounded,
                    title: 'No recurring plans yet',
                    subtitle:
                        'Create a weekly or monthly plan for services you book regularly, like deep cleaning or AC maintenance.',
                  );
                }
                return ListView(
                  children: [
                    for (final plan in plans)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _recurringPlanCard(plan, scheme),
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

  Widget _recurringPlanCard(Map<String, Object?> plan, ColorScheme scheme) {
    final status = '${plan['status'] ?? 'ACTIVE'}';
    final active = status == 'ACTIVE';
    final paused = status == 'PAUSED';
    final frequency = '${plan['frequency'] ?? 'MONTHLY'}';
    final amcId = '${plan['amc_subscription_id'] ?? ''}';
    return SoftCard(
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${plan['service_name']}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 14.5,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(status),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            '${frequency == 'WEEKLY' ? 'Weekly' : 'Monthly'} • ${plan['scheduled_slot']} • ${fmtMoney((plan['price'] as num?)?.toDouble() ?? 0)} + tax'
            '${amcId.isNotEmpty ? ' • AMC linked' : ''}',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 2),
          Text(
            '${plan['address_text'] ?? ''}',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Text(
            active
                ? 'Next visit: ${fmtDateShort('${plan['next_run_date']}')}'
                : paused
                    ? 'Paused • would resume from ${fmtDateShort('${plan['next_run_date']}')}'
                    : 'Cancelled',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: active ? scheme.primary : scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${plan['visits_total'] ?? 0} visit(s) generated • ${plan['visits_booked'] ?? 0} booking(s)',
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: () => _showVisits(plan),
                icon: const Icon(Icons.history_rounded, size: 16),
                label: const Text('Visits'),
              ),
              if (active)
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _skip(plan),
                  icon: const Icon(Icons.skip_next_rounded, size: 16),
                  label: const Text('Skip next'),
                ),
              if (active)
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _setStatus(plan, 'PAUSED'),
                  icon:
                      const Icon(Icons.pause_circle_outline_rounded, size: 16),
                  label: const Text('Pause'),
                ),
              if (paused)
                ElevatedButton.icon(
                  onPressed: _busy ? null : () => _setStatus(plan, 'ACTIVE'),
                  icon: const Icon(Icons.play_circle_outline_rounded, size: 16),
                  label: const Text('Resume'),
                ),
              if (active || paused)
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _setStatus(plan, 'CANCELLED'),
                  icon: const Icon(Icons.cancel_outlined, size: 16),
                  label: const Text('Cancel'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showVisits(Map<String, Object?> plan) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.7,
        child: _RecurringVisitsSheet(plan: plan),
      ),
    );
  }
}

class _RecurringVisitsSheet extends ConsumerStatefulWidget {
  final Map<String, Object?> plan;
  const _RecurringVisitsSheet({required this.plan});

  @override
  ConsumerState<_RecurringVisitsSheet> createState() =>
      _RecurringVisitsSheetState();
}

class _RecurringVisitsSheetState extends ConsumerState<_RecurringVisitsSheet> {
  late Future<List<Map<String, Object?>>> _future;

  @override
  void initState() {
    super.initState();
    _future = ref.read(dbProvider).getRecurringVisits('${widget.plan['id']}');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Visits • ${widget.plan['service_name']}',
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
          ),
          Text(
            'Upcoming and past visits generated by this recurring plan.',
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
                final visits = snap.data ?? const <Map<String, Object?>>[];
                if (visits.isEmpty) {
                  return const EmptyState(
                    icon: Icons.event_note_outlined,
                    title: 'No visits yet',
                    subtitle:
                        'Visit rows appear here once a booking is generated, skipped or cancelled.',
                  );
                }
                return ListView(
                  children: [
                    for (final v in visits)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: SoftCard(
                          padding: const EdgeInsets.all(11),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Due ${fmtDateShort('${v['due_date']}')}'
                                      '${'${v['booking_number'] ?? ''}'.isNotEmpty ? ' • Booking #${v['booking_number']}' : ''}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Text(
                                      '${v['booking_status'] != null && '${v['booking_status']}'.isNotEmpty ? 'Booking status: ${v['booking_status']} • ' : ''}Recorded ${fmtDateShort('${v['created_at']}')}',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              StatusBadge('${v['status'] ?? 'BOOKED'}'),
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

class _CreateRecurringSheet extends ConsumerStatefulWidget {
  final int uid;
  const _CreateRecurringSheet({required this.uid});

  @override
  ConsumerState<_CreateRecurringSheet> createState() =>
      _CreateRecurringSheetState();
}

class _CreateRecurringSheetState extends ConsumerState<_CreateRecurringSheet> {
  final _addressText = TextEditingController();
  final _instructions = TextEditingController();
  List<Map<String, Object?>>? _services;
  List<Map<String, Object?>> _addresses = const [];
  List<Map<String, Object?>> _amcs = const [];
  String? _serviceId;
  String? _addressId;
  String _frequency = 'MONTHLY';
  String _slot = _slots.first;
  String? _amcId;
  DateTime _start = DateTime.now();
  bool _saving = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _addressText.dispose();
    _instructions.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final db = ref.read(dbProvider);
    final services = await db.getServices(activeOnly: true);
    final addresses = await db.getAddresses(widget.uid);
    final amcs = await db.getAmcSubscriptions(widget.uid);
    if (!mounted) return;
    setState(() {
      _services = services;
      _addresses = addresses;
      _amcs = amcs.where((a) => '${a['status']}' == 'ACTIVE').toList();
      _loading = false;
      _serviceId ??= services.isEmpty ? null : '${services.first['id']}';
      _addressId = addresses.isEmpty ? null : '${addresses.first['id']}';
      if (addresses.isNotEmpty) {
        _addressText.text = '${addresses.first['address_text'] ?? ''}';
      }
    });
  }

  Future<void> _pickStart() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2, 12, 31),
      initialDate: _start.isBefore(now) ? now : _start,
    );
    if (picked != null && mounted) setState(() => _start = picked);
  }

  String _d(DateTime t) =>
      '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  Future<void> _submit() async {
    if (_saving) return;
    final services = _services ?? const <Map<String, Object?>>[];
    final service = _firstWhereId(services, _serviceId);
    final addressMap = _firstWhereId(_addresses, _addressId);
    String savedAddressText(Map<String, Object?>? a) {
      if (a == null) return '';
      final parts = [
        '${a['line1'] ?? ''}'.trim(),
        '${a['city'] ?? ''}'.trim(),
        '${a['pincode'] ?? ''}'.trim(),
      ].where((p) => p.isNotEmpty);
      return parts.join(', ');
    }

    final savedText = savedAddressText(addressMap);
    final addressText = _addresses.isNotEmpty
        ? (savedText.isNotEmpty
            ? savedText
            : '${addressMap?['address_text'] ?? _addressText.text}')
        : _addressText.text;
    if (service == null) {
      setState(() => _error = 'Choose a service for this plan.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final err = await ref.read(dbProvider).createRecurringPlan(
          customerUserId: widget.uid,
          serviceId: '${service['id']}',
          serviceName: '${service['name']}',
          categoryName: '${service['category_name'] ?? ''}',
          price: (service['price'] as num?)?.toDouble() ?? 0,
          addressId: _addresses.isNotEmpty ? _addressId : null,
          addressText: addressText,
          frequency: _frequency,
          scheduledSlot: _slot,
          instructions: _instructions.text,
          paymentMethod: 'Cash on Service',
          startDate: _d(_start),
          amcSubscriptionId: _amcId,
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

  InputDecoration _dropDecoration(String label) => InputDecoration(
        labelText: label,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final services = _services ?? const <Map<String, Object?>>[];
    final selectedService = _firstWhereId(services, _serviceId);
    final price = (selectedService?['price'] as num?)?.toDouble() ?? 0;
    final tax = double.parse((price * 0.18).toStringAsFixed(2));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'New recurring plan',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
          ),
          Text(
            'Servia will create a booking for each due visit using the service price plus 18% tax.',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : services.isEmpty
                    ? const EmptyState(
                        icon: Icons.design_services_outlined,
                        title: 'No services available',
                        subtitle:
                            'Services must be active in the catalogue before a recurring plan can be created.',
                      )
                    : ListView(
                        children: [
                          DropdownButtonFormField<String>(
                            initialValue: _serviceId,
                            isExpanded: true,
                            decoration: _dropDecoration('Service'),
                            items: [
                              for (final s in services)
                                DropdownMenuItem(
                                  value: '${s['id']}',
                                  child: Text(
                                    '${s['name']} • ${fmtMoney((s['price'] as num?)?.toDouble() ?? 0)}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (v) => setState(() => _serviceId = v),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Frequency',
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
                                label: 'Weekly',
                                selected: _frequency == 'WEEKLY',
                                onTap: () =>
                                    setState(() => _frequency = 'WEEKLY'),
                              ),
                              ChoicePill(
                                label: 'Monthly',
                                selected: _frequency == 'MONTHLY',
                                onTap: () =>
                                    setState(() => _frequency = 'MONTHLY'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: _slot,
                            isExpanded: true,
                            decoration: _dropDecoration('Preferred time slot'),
                            items: [
                              for (final s in _slots)
                                DropdownMenuItem(
                                  value: s,
                                  child: Text(
                                    s,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (v) =>
                                setState(() => _slot = v ?? _slots.first),
                          ),
                          const SizedBox(height: 12),
                          if (_addresses.isNotEmpty)
                            DropdownButtonFormField<String>(
                              initialValue: _addressId,
                              isExpanded: true,
                              decoration: _dropDecoration('Service address'),
                              items: [
                                for (final a in _addresses)
                                  DropdownMenuItem(
                                    value: '${a['id']}',
                                    child: Text(
                                      '${a['address_text'] ?? a['label'] ?? 'Saved address'}',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (v) => setState(() => _addressId = v),
                            )
                          else
                            TextField(
                              controller: _addressText,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                labelText: 'Service address',
                                hintText: 'House / flat, street, area, city',
                              ),
                            ),
                          const SizedBox(height: 12),
                          if (_amcs.isNotEmpty)
                            DropdownButtonFormField<String>(
                              initialValue: _amcId ?? '',
                              isExpanded: true,
                              decoration: _dropDecoration(
                                  'Link to AMC subscription (optional)'),
                              items: [
                                const DropdownMenuItem<String>(
                                  value: '',
                                  child: Text('None'),
                                ),
                                for (final a in _amcs)
                                  DropdownMenuItem<String>(
                                    value: '${a['id']}',
                                    child: Text(
                                      '${a['plan_name'] ?? 'AMC plan'}',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (v) => setState(() =>
                                  _amcId = (v == null || v.isEmpty) ? null : v),
                            ),
                          if (_amcs.isNotEmpty) const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'First visit: ${_d(_start)}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _pickStart,
                                icon: const Icon(Icons.edit_calendar_rounded,
                                    size: 16),
                                label: const Text('Change date'),
                              ),
                            ],
                          ),
                          TextField(
                            controller: _instructions,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Instructions (optional)',
                              hintText: 'e.g. Ring the bell, gate code 1234',
                            ),
                          ),
                          const SizedBox(height: 10),
                          SoftCard(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Per visit: ${fmtMoney(price)} + 18% tax ${fmtMoney(tax)}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                Text(
                                  fmtMoney(price + tax),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 15,
                                    color: scheme.primary,
                                  ),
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
                                  fontWeight: FontWeight.w700,
                                ),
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
                  onPressed: (_saving || _loading) ? null : _submit,
                  icon: const Icon(Icons.event_repeat_rounded, size: 17),
                  label: Text(_saving ? 'Creating…' : 'Create plan'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
