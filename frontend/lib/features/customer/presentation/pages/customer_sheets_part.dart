part of 'customer_portal.dart';

class _BookingSheet extends ConsumerStatefulWidget {
  final Map<String, Object?> service;
  const _BookingSheet({required this.service});

  @override
  ConsumerState<_BookingSheet> createState() => _BookingSheetState();
}

class _BookingSheetState extends ConsumerState<_BookingSheet> {
  final _addrCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _couponCtrl = TextEditingController();
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  String _slot = _slots[1];
  String _paymentMethod = 'Demo UPI';
  double _discount = 0;
  String? _couponMsg;
  bool _couponOk = false;
  bool _metaLoading = true;
  bool _submitting = false;
  List<Map<String, Object?>> _addresses = [];
  List<Map<String, Object?>> _coupons = [];
  double _walletBalance = 0;

  @override
  void initState() {
    super.initState();
    _loadMeta();
  }

  @override
  void dispose() {
    _addrCtrl.dispose();
    _notesCtrl.dispose();
    _couponCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMeta() async {
    final db = ref.read(dbProvider);
    final uid = ref.read(sessionProvider).userId!;
    final addresses = await db.getAddresses(uid);
    final coupons = await db.getCoupons(activeOnly: true);
    final wallet = await db.getDemoWalletBalance(uid);
    if (!mounted) return;
    final def = addresses.where((a) => a['is_default'] == 1).toList();
    final first = def.isNotEmpty
        ? def.first
        : (addresses.isNotEmpty ? addresses.first : null);
    setState(() {
      _addresses = addresses;
      _coupons = coupons;
      _walletBalance = wallet;
      if (first != null) {
        _addrCtrl.text =
            '${first['line1']}, ${first['city']} ${first['pincode'] ?? ''}'
                .trim();
      }
      _metaLoading = false;
    });
  }

  double get _price => (widget.service['price'] as num?)?.toDouble() ?? 0;
  BookingQuote get _quote =>
      BookingQuote.calculate(price: _price, discount: _discount);
  double get _tax => _quote.tax;
  double get _total => _quote.total;

  Future<void> _applyCoupon(String code) async {
    final c = code.trim().toUpperCase();
    if (c.isEmpty) {
      showServiaSnack(context, 'Enter a coupon code first.', error: true);
      return;
    }
    final r = await ref
        .read(dbProvider)
        .validateCoupon(c, _price, ref.read(sessionProvider).userId);
    if (!mounted) return;
    final ok = r != null && r['ok'] == 1;
    setState(() {
      _couponCtrl.text = c;
      _couponOk = ok;
      if (ok) {
        _discount = (r['discount_amount'] as num?)?.toDouble() ?? 0;
        _couponMsg =
            'Coupon $c applied — you save ${fmtMoney(_discount)} (demo).';
      } else {
        _discount = 0;
        _couponMsg = '${r?['error'] ?? 'Invalid coupon code.'}';
      }
    });
  }

  void _clearCoupon() {
    setState(() {
      _couponCtrl.clear();
      _discount = 0;
      _couponMsg = null;
      _couponOk = false;
    });
  }

  Future<void> _confirm() async {
    if (_submitting) return;
    final addr = _addrCtrl.text.trim();
    if (addr.isEmpty) {
      showServiaSnack(context, 'Please enter the service address.',
          error: true);
      return;
    }
    final session = ref.read(sessionProvider);
    final db = ref.read(dbProvider);
    if (_paymentMethod == 'Demo Wallet' && _walletBalance < _total) {
      showServiaSnack(
        context,
        'Insufficient demo wallet balance (${fmtMoney(_walletBalance)}). Add money in the Wallet tab or choose another method.',
        error: true,
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      final appliedCode =
          _discount > 0 ? _couponCtrl.text.trim().toUpperCase() : null;
      final bookingId = await db.createBookingV2(
        customerUserId: session.userId,
        customerName: session.name,
        customerPhone: session.phone,
        serviceId: '${widget.service['id']}',
        serviceName: '${widget.service['name']}',
        categoryName: '${widget.service['category_name']}',
        price: _price,
        discountAmount: _discount,
        taxAmount: _tax,
        totalAmount: _total,
        addressText: addr,
        scheduledDate: fmtDateShort(_date.toIso8601String()),
        scheduledSlot: _slot,
        instructions: _notesCtrl.text.trim(),
        couponCode: appliedCode,
        paymentMethod: _paymentMethod,
      );
      if (appliedCode != null) {
        await db.recordCouponUsage(
          code: appliedCode,
          userId: session.userId,
          bookingId: bookingId,
          discountAmount: _discount,
        );
      }
      String payNote = '';
      if (_paymentMethod != 'Cash on Service') {
        if (!mounted) return;
        final paid = await _simulateDemoPayment(
          context,
          _total,
          _paymentMethod,
          'Pay for ${widget.service['name']}',
        );
        await db.saveDemoPayment(
          id: db.newId(),
          bookingId: bookingId,
          amount: _total,
          method: _paymentMethod,
          succeeded: paid,
        );
        await db.logAudit(
          actorUserId: session.userId!,
          actorRole: 'customer',
          action: paid ? 'payment_success' : 'payment_failed',
          entityType: 'booking',
          entityId: bookingId,
          details: '$_paymentMethod • ${fmtMoney(_total)} (demo)',
        );
        payNote = paid
            ? ' Demo payment successful.'
            : ' Demo payment failed — you can retry from the booking later.';
      } else {
        payNote = ' Pay ${fmtMoney(_total)} in cash to the provider (demo).';
      }
      if (!mounted) return;
      Navigator.pop(context, true);
      showServiaSnack(
        context,
        'Booking created successfully. Booking #${shortId(bookingId)}.$payNote',
      );
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        showServiaSnack(context, 'Could not create booking: $e', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Book ${widget.service['name']}',
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 2),
          Text(
            '${widget.service['category_name']} • ${widget.service['duration_minutes']} mins • ${widget.service['warranty'] ?? 'Warranty N/A'}',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          if (_metaLoading) const LinearProgressIndicator(),
          const Text(
            'Service address',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
          const SizedBox(height: 6),
          if (_addresses.isNotEmpty)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final a in _addresses)
                  ChoicePill(
                    label: '${a['label']}: ${a['line1']}, ${a['city']}',
                    icon: Icons.location_on_outlined,
                    selected: _addrCtrl.text ==
                        '${a['line1']}, ${a['city']} ${a['pincode'] ?? ''}'
                            .trim(),
                    onTap: () => setState(() {
                      _addrCtrl.text =
                          '${a['line1']}, ${a['city']} ${a['pincode'] ?? ''}'
                              .trim();
                    }),
                  ),
              ],
            ),
          const SizedBox(height: 8),
          TextField(
            controller: _addrCtrl,
            decoration: const InputDecoration(
              labelText: 'Address / landmark for the visit',
              prefixIcon: Icon(Icons.home_outlined),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Schedule',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 60)),
                  initialDate: _date,
                );
                if (picked != null) setState(() => _date = picked);
              },
              icon: const Icon(Icons.calendar_today_rounded, size: 16),
              label: Text(fmtDateShort(_date.toIso8601String())),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in _slots)
                ChoicePill(
                  label: s,
                  selected: _slot == s,
                  onTap: () => setState(() => _slot = s),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notesCtrl,
            decoration: const InputDecoration(
              labelText: 'Problem / instructions (optional)',
              prefixIcon: Icon(Icons.notes_rounded),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Coupon & offers',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _couponCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Coupon code',
                    prefixIcon: Icon(Icons.local_offer_outlined),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () => _applyCoupon(_couponCtrl.text),
                child: const Text('Apply'),
              ),
            ],
          ),
          if (_coupons.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in _coupons.take(4))
                  ActionChip(
                    avatar: const Icon(Icons.local_offer_rounded, size: 15),
                    label: Text(
                      '${c['code']} • ${c['title'] ?? ''}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    onPressed: () => _applyCoupon('${c['code']}'),
                  ),
              ],
            ),
          ],
          if (_couponMsg != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _couponMsg!,
                      style: TextStyle(
                        color: _couponOk
                            ? ServiaTheme.success
                            : ServiaTheme.danger,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  if (_couponOk)
                    TextButton(
                      onPressed: _clearCoupon,
                      child: const Text('Remove'),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          const Text(
            'Payment method (demo / local only)',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final m in const [
                'Demo UPI',
                'Demo Card',
                'Demo Wallet',
                'Cash on Service',
              ])
                ChoicePill(
                  label: m,
                  icon: m == 'Demo Wallet'
                      ? Icons.account_balance_wallet_outlined
                      : m == 'Cash on Service'
                          ? Icons.payments_outlined
                          : Icons.credit_card_rounded,
                  selected: _paymentMethod == m,
                  onTap: () => setState(() => _paymentMethod = m),
                ),
            ],
          ),
          if (_paymentMethod == 'Demo Wallet')
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _walletBalance >= _total
                    ? 'Demo wallet balance: ${fmtMoney(_walletBalance)} — enough for this booking.'
                    : 'Demo wallet balance: ${fmtMoney(_walletBalance)} — add money from the Wallet tab (need ${fmtMoney(_total)}).',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _walletBalance >= _total
                      ? ServiaTheme.success
                      : ServiaTheme.danger,
                ),
              ),
            ),
          const SizedBox(height: 12),
          SoftCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                _sumRow('Service price', fmtMoney(_price)),
                _sumRow('Coupon discount', '-${fmtMoney(_discount)}'),
                _sumRow('Tax (18% demo)', fmtMoney(_tax)),
                const Divider(height: 18),
                _sumRow('Total payable', fmtMoney(_total), bold: true),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _submitting ? null : _confirm,
              icon: _submitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_circle_outline_rounded),
              label: Text('Confirm booking • ${fmtMoney(_total)}'),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'By confirming you agree this is a local demo booking. No real payment is processed and no real provider is dispatched.',
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _sumRow(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w900 : FontWeight.w500,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
              color: bold ? ServiaTheme.orange : null,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// ADDRESS SHEET
// ---------------------------------------------------------------------------

class _AddressSheet extends ConsumerStatefulWidget {
  const _AddressSheet();

  @override
  ConsumerState<_AddressSheet> createState() => _AddressSheetState();
}

class _AddressSheetState extends ConsumerState<_AddressSheet> {
  late Future<List<Map<String, Object?>>> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    final uid = ref.read(sessionProvider).userId!;
    _future = ref.read(dbProvider).getAddresses(uid);
  }

  Future<void> _addAddress() async {
    final label = TextEditingController(text: 'Home');
    final line1 = TextEditingController();
    final line2 = TextEditingController();
    final city = TextEditingController(text: 'Gurgaon');
    final pincode = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add address'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: label,
                decoration: const InputDecoration(labelText: 'Label'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: line1,
                decoration: const InputDecoration(
                  labelText: 'Flat / house / street',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: line2,
                decoration:
                    const InputDecoration(labelText: 'Landmark (optional)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: city,
                decoration: const InputDecoration(labelText: 'City'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: pincode,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Pincode'),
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
            child: const Text('Save address'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (line1.text.trim().isEmpty || city.text.trim().isEmpty) {
      if (mounted) {
        showServiaSnack(context, 'Address line and city are required.',
            error: true);
      }
      return;
    }
    final db = ref.read(dbProvider);
    final uid = ref.read(sessionProvider).userId!;
    final existing = await db.getAddresses(uid);
    await db.saveAddress({
      'id': db.newId(),
      'user_id': uid,
      'label': label.text.trim().isEmpty ? 'Home' : label.text.trim(),
      'line1': line1.text.trim(),
      'line2': line2.text.trim(),
      'city': city.text.trim(),
      'state': 'Haryana',
      'pincode': pincode.text.trim(),
      'latitude': null,
      'longitude': null,
      'is_default': existing.isEmpty ? 1 : 0,
      'created_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    });
    if (mounted) setState(_reload);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Saved addresses',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
                ),
              ),
              ElevatedButton.icon(
                onPressed: _addAddress,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: FutureBuilder<List<Map<String, Object?>>>(
              future: _future,
              builder: (context, snap) {
                final list = snap.data ?? [];
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (list.isEmpty) {
                  return const EmptyState(
                    icon: Icons.location_off_outlined,
                    title: 'No addresses saved',
                    subtitle:
                        'Add your home or office address for faster booking.',
                  );
                }
                return ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final a = list[i];
                    final isDefault = a['is_default'] == 1;
                    return SoftCard(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Icon(
                            a['label'] == 'Office'
                                ? Icons.business_rounded
                                : Icons.home_rounded,
                            color: ServiaTheme.orange,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      '${a['label']}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    if (isDefault) ...[
                                      const SizedBox(width: 6),
                                      const StatusBadge(
                                        'ACTIVE',
                                        label: 'DEFAULT',
                                      ),
                                    ],
                                  ],
                                ),
                                Text(
                                  '${a['line1']}, ${a['city']} ${a['pincode'] ?? ''}',
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ],
                            ),
                          ),
                          if (!isDefault)
                            IconButton(
                              tooltip: 'Set as default',
                              onPressed: () async {
                                await ref.read(dbProvider).setDefaultAddress(
                                      ref.read(sessionProvider).userId!,
                                      '${a['id']}',
                                    );
                                if (mounted) setState(_reload);
                              },
                              icon: const Icon(Icons.check_circle_outline),
                            ),
                          IconButton(
                            tooltip: 'Delete address',
                            onPressed: () async {
                              await ref.read(dbProvider).deleteAddress(
                                    '${a['id']}',
                                  );
                              if (mounted) setState(_reload);
                            },
                            icon: const Icon(Icons.delete_outline),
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
// FAVOURITES SHEET
// ---------------------------------------------------------------------------

class _FavoritesSheet extends ConsumerStatefulWidget {
  const _FavoritesSheet();

  @override
  ConsumerState<_FavoritesSheet> createState() => _FavoritesSheetState();
}

class _FavoritesSheetState extends ConsumerState<_FavoritesSheet> {
  late Future<List<Map<String, Object?>>> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = ref
        .read(dbProvider)
        .getFavorites(ref.read(sessionProvider).userId!, type: 'service');
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Favourite services',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: FutureBuilder<List<Map<String, Object?>>>(
              future: _future,
              builder: (context, snap) {
                final list = snap.data ?? [];
                if (list.isEmpty) {
                  return const EmptyState(
                    icon: Icons.favorite_border_rounded,
                    title: 'No favourites yet',
                    subtitle:
                        'Tap the heart icon on any service to save it for quick booking.',
                  );
                }
                return ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final f = list[i];
                    return SoftCard(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          const Icon(Icons.favorite_rounded,
                              color: ServiaTheme.danger),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${f['name'] ?? f['item_id']}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Remove favourite',
                            onPressed: () async {
                              await ref.read(dbProvider).toggleFavorite(
                                    userId: ref.read(sessionProvider).userId!,
                                    itemType: 'service',
                                    itemId: '${f['item_id']}',
                                  );
                              ref.invalidate(favoritesProvider);
                              if (mounted) setState(_reload);
                            },
                            icon: const Icon(Icons.delete_outline),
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
// LOYALTY & REFERRALS SHEET
// ---------------------------------------------------------------------------

class _LoyaltySheet extends ConsumerStatefulWidget {
  const _LoyaltySheet();

  @override
  ConsumerState<_LoyaltySheet> createState() => _LoyaltySheetState();
}

class _LoyaltySheetState extends ConsumerState<_LoyaltySheet> {
  late Future<Map<String, Object?>> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = () async {
      final db = ref.read(dbProvider);
      final uid = ref.read(sessionProvider).userId!;
      final points = await db.getLoyaltyPoints(uid);
      final history = await db.getLoyaltyHistory(uid);
      final referrals = await db.getReferrals(uid);
      return {'points': points, 'history': history, 'referrals': referrals};
    }();
  }

  Future<void> _addReferral() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Refer a friend (demo)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Friend name'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Friend phone'),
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
            child: const Text('Save referral'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (name.text.trim().length < 2 || phone.text.trim().length < 7) {
      if (mounted) {
        showServiaSnack(context, 'Enter a valid name and phone number.',
            error: true);
      }
      return;
    }
    final db = ref.read(dbProvider);
    final uid = ref.read(sessionProvider).userId!;
    await db.createReferral(
      referrerUserId: uid,
      name: name.text.trim(),
      phone: phone.text.trim(),
    );
    await db.addLoyaltyPoints(
      userId: uid,
      points: 50,
      type: 'CREDIT',
      note: 'Referral bonus for ${name.text.trim()} (demo)',
    );
    if (!mounted) return;
    showServiaSnack(context, 'Referral saved and 50 bonus demo points added.');
    setState(_reload);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      child: FutureBuilder<Map<String, Object?>>(
        future: _future,
        builder: (context, snap) {
          final data = snap.data ?? {};
          final points = (data['points'] as num?)?.toInt() ?? 0;
          final history =
              (data['history'] as List?)?.cast<Map<String, Object?>>() ??
                  const <Map<String, Object?>>[];
          final referrals =
              (data['referrals'] as List?)?.cast<Map<String, Object?>>() ??
                  const <Map<String, Object?>>[];
          final progress = ((points % 500) / 500).clamp(0.0, 1.0);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Loyalty & referrals',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
              ),
              const SizedBox(height: 10),
              GradientHero(
                eyebrow: 'Loyalty points',
                title: '$points points',
                subtitle:
                    'Earn 500 demo points per ₹1,000 of completed bookings (referral bonus: 50 points).',
                icon: Icons.stars_rounded,
                colors: const [
                  Color(0xFF92400E),
                  Color(0xFFD97706),
                  Color(0xFFFBBF24),
                ],
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 7,
                        backgroundColor: Colors.white.withValues(alpha: 0.25),
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${500 - (points % 500)} points to next ₹100 demo voucher tier',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Referral code: REF-${ref.read(sessionProvider).userId}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: _addReferral,
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                    label: const Text('Refer a friend'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView(
                  children: [
                    const Text(
                      'Your referrals',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    if (referrals.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          'No referrals yet. Refer a friend to earn 50 bonus demo points.',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      ),
                    ...referrals.map(
                      (r) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.card_giftcard_rounded),
                        title: Text('${r['referred_name']}'),
                        subtitle: Text(
                          '${r['referred_phone']} • Code ${r['code']} • Reward ${fmtMoney((r['reward_amount'] as num?)?.toDouble() ?? 0)}',
                        ),
                        trailing: StatusBadge('${r['status']}'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Points history',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    if (history.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          'No loyalty activity yet.',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      ),
                    ...history.map(
                      (h) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: Icon(
                          '${h['type']}' == 'CREDIT'
                              ? Icons.add_circle_outline
                              : Icons.remove_circle_outline,
                          color: '${h['type']}' == 'CREDIT'
                              ? ServiaTheme.success
                              : ServiaTheme.danger,
                        ),
                        title: Text(
                          '${h['type']} ${h['points']} pts • ${h['note'] ?? ''}',
                        ),
                        subtitle: Text(fmtDate('${h['created_at']}')),
                      ),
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
}

// ---------------------------------------------------------------------------
// MEMBERSHIP & AMC SHEET
// ---------------------------------------------------------------------------

class _MembershipSheet extends ConsumerStatefulWidget {
  const _MembershipSheet();

  @override
  ConsumerState<_MembershipSheet> createState() => _MembershipSheetState();
}

class _MembershipSheetState extends ConsumerState<_MembershipSheet> {
  late Future<Map<String, Object?>> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = () async {
      final db = ref.read(dbProvider);
      final uid = ref.read(sessionProvider).userId!;
      final plans = await db.getAmcPlans();
      final subs = await db.getAmcSubscriptions(uid);
      final mems = await db.getMemberships(uid);
      return {'plans': plans, 'subs': subs, 'mems': mems};
    }();
  }

  Future<void> _buyMembership(
      String name, double price, String benefits) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Buy $name (demo)'),
        content: Text(
          'Activate $name for ${fmtMoney(price)} per year?\n\n$benefits\n\nThis is a simulated purchase. No real money is charged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm demo purchase'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final db = ref.read(dbProvider);
    final uid = ref.read(sessionProvider).userId!;
    await db.createMembership(
      userId: uid,
      planName: name,
      price: price,
      benefits: benefits,
    );
    await db.logAudit(
      actorUserId: uid,
      actorRole: 'customer',
      action: 'membership_purchased',
      entityType: 'membership',
      details: '$name (demo ${fmtMoney(price)})',
    );
    if (!mounted) return;
    showServiaSnack(context, '$name activated (demo).');
    setState(_reload);
  }

  Future<void> _subscribeAmc(Map<String, Object?> plan) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Subscribe to ${plan['name']}'),
        content: Text(
          '${plan['description']}\n\nPrice: ${fmtMoney((plan['price'] as num?)?.toDouble() ?? 0)} for ${plan['duration_months']} months.\nIncludes: ${plan['services_included']}\n\nDemo subscription only — no real payment is collected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm subscription'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final db = ref.read(dbProvider);
    final uid = ref.read(sessionProvider).userId!;
    await db.subscribeAmc(
      userId: uid,
      planId: '${plan['id']}',
      planName: '${plan['name']}',
    );
    await db.logAudit(
      actorUserId: uid,
      actorRole: 'customer',
      action: 'amc_subscribed',
      entityType: 'amc_plan',
      entityId: '${plan['id']}',
      details: '${plan['name']} (demo)',
    );
    if (!mounted) return;
    showServiaSnack(context, 'AMC plan subscribed (demo).');
    setState(_reload);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      child: FutureBuilder<Map<String, Object?>>(
        future: _future,
        builder: (context, snap) {
          final data = snap.data ?? {};
          final plans =
              (data['plans'] as List?)?.cast<Map<String, Object?>>() ??
                  const <Map<String, Object?>>[];
          final subs = (data['subs'] as List?)?.cast<Map<String, Object?>>() ??
              const <Map<String, Object?>>[];
          final mems = (data['mems'] as List?)?.cast<Map<String, Object?>>() ??
              const <Map<String, Object?>>[];
          return ListView(
            children: [
              const Text(
                'Membership & AMC',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
              ),
              const SizedBox(height: 2),
              Text(
                'Demo plans stored locally. No real payment is processed.',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              const Text(
                'Servia membership',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              SoftCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.workspace_premium_rounded,
                          color: ServiaTheme.orange,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Servia Plus',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        Text(
                          '₹299 / year',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            color: scheme.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Priority support, extra 5% off demo bookings and free reschedule protection.',
                      style: TextStyle(fontSize: 12.5),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => _buyMembership(
                          'Servia Plus',
                          299,
                          'Priority support, extra discounts and free reschedule protection (demo).',
                        ),
                        child: const Text('Buy Servia Plus (demo)'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SoftCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.diamond_rounded,
                          color: Color(0xFF7C3AED),
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Servia Elite',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        Text(
                          '₹599 / year',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            color: scheme.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Dedicated relationship manager, priority slot booking and 2 free demo inspections.',
                      style: TextStyle(fontSize: 12.5),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => _buyMembership(
                          'Servia Elite',
                          599,
                          'Dedicated manager, priority slots and free inspections (demo).',
                        ),
                        child: const Text('Buy Servia Elite (demo)'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              if (mems.isNotEmpty) ...[
                const Text(
                  'Your memberships',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                ...mems.map(
                  (m) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.verified_rounded),
                    title: Text('${m['plan_name']}'),
                    subtitle: Text(
                      '${m['status']} • valid till ${fmtDateShort('${m['expires_at']}')}',
                    ),
                  ),
                ),
              ],
              const Divider(height: 24),
              const Text(
                'Annual maintenance contracts (AMC)',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              if (plans.isEmpty)
                Text(
                  'No AMC plans available.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ...plans.map(
                (p) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SoftCard(
                    padding: const EdgeInsets.all(13),
                    child: Row(
                      children: [
                        const Icon(Icons.build_circle_outlined,
                            color: ServiaTheme.info),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${p['name']}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                '${p['description']} • ${fmtMoney((p['price'] as num?)?.toDouble() ?? 0)} / ${p['duration_months']} months',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: () => _subscribeAmc(p),
                          child: const Text('Subscribe'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (subs.isNotEmpty) ...[
                const SizedBox(height: 6),
                const Text(
                  'Active AMC subscriptions',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                ...subs.map(
                  (s) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.task_alt_rounded,
                        color: ServiaTheme.success),
                    title: Text('${s['plan_name']}'),
                    subtitle: Text(
                      'AMC • ${s['status']} • ends ${fmtDateShort('${s['end_date']}')}',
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
}

// ---------------------------------------------------------------------------
// SOS SHEET
// ---------------------------------------------------------------------------

class _SosSheet extends ConsumerStatefulWidget {
  const _SosSheet();

  @override
  ConsumerState<_SosSheet> createState() => _SosSheetState();
}

class _SosSheetState extends ConsumerState<_SosSheet> {
  final _desc = TextEditingController();
  String _type = 'Safety concern';
  bool _submitting = false;
  late Future<List<Map<String, Object?>>> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _desc.dispose();
    super.dispose();
  }

  void _reload() {
    final uid = ref.read(sessionProvider).userId!;
    _future = ref.read(dbProvider).getSosReports().then(
          (list) => list
              .where((s) => (s['user_id'] as num?)?.toInt() == uid)
              .toList(),
        );
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_desc.text.trim().length < 5) {
      showServiaSnack(context, 'Please describe the issue briefly.',
          error: true);
      return;
    }
    setState(() => _submitting = true);
    await ref.read(dbProvider).createSos(
          userId: ref.read(sessionProvider).userId,
          type: _type,
          description: _desc.text.trim(),
        );
    if (!mounted) return;
    _desc.clear();
    setState(() {
      _submitting = false;
      _reload();
    });
    showServiaSnack(context, 'Safety report saved locally (demo).');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Safety / SOS (demo)',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
          ),
          const SizedBox(height: 8),
          InfoBanner(
            icon: Icons.warning_amber_rounded,
            title: 'Local demo record only',
            message:
                'Submitting this form saves a safety report in SQLite so an admin can review it. It does NOT contact emergency services, police or anyone in real time.',
            color: ServiaTheme.danger,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in const [
                'Safety concern',
                'Medical emergency',
                'Harassment',
                'Other',
              ])
                ChoicePill(
                  label: t,
                  selected: _type == t,
                  onTap: () => setState(() => _type = t),
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _desc,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Describe the issue',
              prefixIcon: Icon(Icons.notes_rounded),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: ServiaTheme.danger,
              ),
              onPressed: _submitting ? null : _submit,
              icon: const Icon(Icons.sos_rounded),
              label: const Text('Submit safety report (demo)'),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Your previous reports',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: FutureBuilder<List<Map<String, Object?>>>(
              future: _future,
              builder: (context, snap) {
                final list = snap.data ?? [];
                if (list.isEmpty) {
                  return Text(
                    'No safety reports submitted from this account.',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  );
                }
                return ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final s = list[i];
                    return SoftCard(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${s['type']}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  '${s['description']}',
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                                Text(
                                  fmtDate('${s['created_at']}'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          StatusBadge('${s['status']}'),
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
