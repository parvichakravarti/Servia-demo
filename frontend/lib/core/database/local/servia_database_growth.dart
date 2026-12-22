part of 'servia_database.dart';

/// Growth features data layer (V4): provider payouts & statements, quotes and
/// change orders, recurring bookings & AMC visits, and the dispute centre.
/// Implemented as an extension inside the same library so it can reuse the
/// private helpers `_notify`, `_audit`, `_now` and `database`.

double _d(dynamic v) => (v as num?)?.toDouble() ?? 0;
int _i(dynamic v) => (v as num?)?.toInt() ?? 0;

String _dateOnly(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime _advanceFrequency(DateTime from, String frequency) {
  if (frequency == 'WEEKLY') {
    return DateTime(from.year, from.month, from.day + 7);
  }
  final m = from.month + 1;
  final y = from.year + (m - 1) ~/ 12;
  final month = ((m - 1) % 12) + 1;
  final lastDay = DateTime(y, month + 1, 0).day;
  return DateTime(y, month, from.day > lastDay ? lastDay : from.day);
}

extension ServiaGrowthDatabase on ServiaDatabase {
  // =====================================================================
  // PAYOUTS & STATEMENTS
  // =====================================================================

  /// Available balance = unallocated EARNED net earnings. Earnings reserved by
  /// pending/approved payout requests are excluded until rejected or paid.
  Future<double> _availablePayoutBalance(
      DatabaseExecutor db, int providerUserId) async {
    final rows = await db.rawQuery('''
      SELECT
        COALESCE((SELECT SUM(e.net_amount) FROM provider_earnings e
                  WHERE e.provider_user_id = ? AND e.status = 'EARNED'), 0)
        -
        COALESCE((SELECT SUM(pi.amount) FROM payout_items pi
                  JOIN payout_requests pr ON pr.id = pi.payout_id
                  JOIN provider_earnings e2 ON e2.id = pi.earning_id
                  WHERE pr.provider_user_id = ? AND pr.status != 'REJECTED'
                    AND e2.status = 'EARNED'), 0) AS available
    ''', [providerUserId, providerUserId]);
    final v = rows.isEmpty ? 0.0 : _d(rows.first['available']);
    return v <= 0 ? 0 : double.parse(v.toStringAsFixed(2));
  }

  Future<List<Map<String, Object?>>> getPayoutRequests(
      {String? status, int? providerUserId}) async {
    final db = await database;
    final where = <String>[];
    final args = <Object?>[];
    if (status != null && status.isNotEmpty) {
      where.add('p.status = ?');
      args.add(status);
    }
    if (providerUserId != null) {
      where.add('p.provider_user_id = ?');
      args.add(providerUserId);
    }
    return db.rawQuery('''
      SELECT p.*, u.full_name AS provider_name, u.phone AS provider_phone,
        u.username AS provider_username
      FROM payout_requests p
      LEFT JOIN users u ON u.id = p.provider_user_id
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
      ORDER BY p.requested_at DESC
    ''', args);
  }

  Future<Map<String, Object?>> getProviderPayoutSummary(int providerUserId) async {
    final db = await database;
    final available = await _availablePayoutBalance(db, providerUserId);
    final earnings = await db.rawQuery('''
      SELECT e.*, b.booking_number, b.service_name,
        COALESCE((SELECT SUM(pi.amount) FROM payout_items pi
                  JOIN payout_requests pr ON pr.id = pi.payout_id
                  WHERE pi.earning_id = e.id AND pr.status != 'REJECTED'), 0) AS allocated
      FROM provider_earnings e
      LEFT JOIN bookings_v2 b ON b.id = e.booking_id
      WHERE e.provider_user_id = ?
      ORDER BY e.created_at DESC
    ''', [providerUserId]);
    final requests = await getPayoutRequests(providerUserId: providerUserId);
    double sumStatus(String s) => requests
        .where((r) => '${r['status']}' == s)
        .fold<double>(0, (a, r) => a + _d(r['amount']));
    final lifetime = earnings
        .where((e) => ['EARNED', 'PAID'].contains('${e['status']}'))
        .fold<double>(0, (a, e) => a + _d(e['net_amount']));
    return {
      'available': available,
      'pending': double.parse((sumStatus('PENDING') + sumStatus('APPROVED')).toStringAsFixed(2)),
      'paid': double.parse(sumStatus('PAID').toStringAsFixed(2)),
      'lifetimeNet': double.parse(lifetime.toStringAsFixed(2)),
      'earnings': earnings,
      'requests': requests,
    };
  }

  /// Provider requests a withdrawal of [amount] from their available balance.
  /// Returns an error message or null on success. Earnings are allocated FIFO.
  Future<String?> requestPayout(
      {required int providerUserId,
      required double amount,
      String? note}) async {
    final db = await database;
    if (amount.isNaN || amount <= 0) return 'Enter a valid payout amount.';
    final rounded = double.parse(amount.toStringAsFixed(2));
    if (rounded < 1) return 'Minimum payout request is ₹1.';
    final user = await db.query('users',
        where: 'id = ? AND role = ?',
        whereArgs: [providerUserId, 'provider'],
        limit: 1);
    if (user.isEmpty) return 'Provider account not found.';
    String? err;
    final payoutId = newId();
    await db.transaction((txn) async {
      final available = await _availablePayoutBalance(txn, providerUserId);
      if (rounded > available + 0.005) {
        err =
            'Amount exceeds available balance of ₹${available.toStringAsFixed(2)}.';
        return;
      }
      final now = _now();
      await txn.insert('payout_requests', {
        'id': payoutId,
        'provider_user_id': providerUserId,
        'amount': rounded,
        'status': 'PENDING',
        'note': note?.trim().isEmpty ?? true ? null : note!.trim(),
        'requested_at': now,
      });
      final earnings = await txn.query('provider_earnings',
          where: "provider_user_id = ? AND status = 'EARNED'",
          whereArgs: [providerUserId],
          orderBy: 'created_at ASC, id ASC');
      var remaining = rounded;
      for (final e in earnings) {
        if (remaining <= 0.004) break;
        final eid = '${e['id']}';
        final usedRows = await txn.rawQuery(
            "SELECT COALESCE(SUM(pi.amount),0) AS used FROM payout_items pi "
            "JOIN payout_requests pr ON pr.id = pi.payout_id "
            "WHERE pi.earning_id = ? AND pr.status != 'REJECTED'",
            [eid]);
        final used = usedRows.isEmpty ? 0.0 : _d(usedRows.first['used']);
        final free = _d(e['net_amount']) - used;
        if (free <= 0.004) continue;
        final take = free < remaining ? free : remaining;
        await txn.insert('payout_items', {
          'payout_id': payoutId,
          'earning_id': eid,
          'amount': double.parse(take.toStringAsFixed(2)),
        });
        remaining -= take;
      }
    });
    if (err != null) return err;
    await _audit(providerUserId, 'provider', 'payout_requested', 'payout',
        payoutId, 'Requested ₹${rounded.toStringAsFixed(2)}');
    await _notify(
        role: 'admin',
        title: 'New payout request',
        body:
            '${user.first['full_name']} requested a payout of ₹${rounded.toStringAsFixed(2)}.',
        type: 'payout',
        data: payoutId);
    return null;
  }

  /// Admin review: APPROVE / REJECT / PAID (or MARK_PAID).
  /// Rejecting releases reserved earnings; marking paid settles the earnings.
  Future<String?> reviewPayout(
      {required String payoutId,
      required int adminUserId,
      required String action,
      String? adminNote}) async {
    final db = await database;
    if (!await _isAdmin(db, adminUserId)) {
      return 'Only an administrator can review payouts.';
    }
    final rows = await db.query('payout_requests',
        where: 'id = ?', whereArgs: [payoutId], limit: 1);
    if (rows.isEmpty) return 'Payout request not found.';
    final req = rows.first;
    final status = '${req['status']}';
    final now = _now();
    final normalized = action.toUpperCase();
    final note = (adminNote ?? '').trim().isEmpty ? null : adminNote!.trim();
    var title = 'Payout updated';
    var body = '';
    if (normalized == 'APPROVE') {
      if (status != 'PENDING') {
        return 'Only pending payout requests can be approved.';
      }
      await db.update(
          'payout_requests',
          {
            'status': 'APPROVED',
            'admin_note': note,
            'reviewed_at': now,
          },
          where: 'id = ?',
          whereArgs: [payoutId]);
      title = 'Payout approved';
      body = 'Your payout of ₹${_d(req['amount']).toStringAsFixed(2)} was approved and is queued for transfer.';
    } else if (normalized == 'REJECT') {
      if (status != 'PENDING' && status != 'APPROVED') {
        return 'This payout request can no longer be rejected.';
      }
      await db.transaction((txn) async {
        await txn.update(
            'payout_requests',
            {
              'status': 'REJECTED',
              'admin_note': note,
              'reviewed_at': now,
            },
            where: 'id = ?',
            whereArgs: [payoutId]);
        await txn
            .delete('payout_items', where: 'payout_id = ?', whereArgs: [payoutId]);
      });
      title = 'Payout rejected';
      body = 'Your payout request of ₹${_d(req['amount']).toStringAsFixed(2)} was rejected and the amount is back in your available balance.';
    } else if (normalized == 'PAID' || normalized == 'MARK_PAID') {
      if (status != 'APPROVED') {
        return 'Only approved payout requests can be marked as paid.';
      }
      final ref = 'PAY-${payoutId.substring(0, 8).toUpperCase()}';
      // Earnings stay EARNED; the PAID payout request + payout_items allocation
      // mark exactly the amount that has been withdrawn, so partial payouts
      // leave the remaining balance available.
      await db.update(
          'payout_requests',
          {
            'status': 'PAID',
            'paid_at': now,
            'payout_ref': ref,
            if (note != null) 'admin_note': note,
          },
          where: 'id = ?',
          whereArgs: [payoutId]);
      title = 'Payout paid';
      body = 'Your payout of ₹${_d(req['amount']).toStringAsFixed(2)} was marked as PAID (ref $ref).';
    } else {
      return 'Unsupported payout action.';
    }
    await _audit(adminUserId, 'admin', 'payout_${normalized.toLowerCase()}',
        'payout', payoutId, note ?? 'Payout $normalized');
    await _notify(
        userId: _i(req['provider_user_id']),
        role: 'provider',
        title: title,
        body: '$body${note == null ? '' : ' Note: $note'}',
        type: 'payout',
        data: payoutId);
    return null;
  }

  /// Statement rows + totals for a provider in an optional date range.
  Future<Map<String, Object?>> getProviderStatement(int providerUserId,
      {DateTime? from, DateTime? to}) async {
    final summary = await getProviderPayoutSummary(providerUserId);
    final earnings = (summary['earnings'] as List)
        .cast<Map<String, Object?>>()
        .where((e) {
      final t = DateTime.tryParse('${e['created_at'] ?? ''}');
      if (t == null) return true;
      if (from != null && t.isBefore(from)) return false;
      if (to != null && t.isAfter(to.add(const Duration(days: 1)))) return false;
      return true;
    }).toList();
    final payouts = (summary['requests'] as List)
        .cast<Map<String, Object?>>()
        .where((p) {
      final t = DateTime.tryParse('${p['requested_at'] ?? ''}');
      if (t == null) return true;
      if (from != null && t.isBefore(from)) return false;
      if (to != null && t.isAfter(to.add(const Duration(days: 1)))) return false;
      return true;
    }).toList();
    final gross = earnings.fold<double>(0, (a, e) => a + _d(e['amount']));
    final commission =
        earnings.fold<double>(0, (a, e) => a + _d(e['commission_amount']));
    final net = earnings.fold<double>(0, (a, e) => a + _d(e['net_amount']));
    return {
      'earnings': earnings,
      'payouts': payouts,
      'gross': double.parse(gross.toStringAsFixed(2)),
      'commission': double.parse(commission.toStringAsFixed(2)),
      'net': double.parse(net.toStringAsFixed(2)),
      'available': summary['available'],
      'pending': summary['pending'],
      'paid': summary['paid'],
      'from': from == null ? null : _dateOnly(from),
      'to': to == null ? null : _dateOnly(to),
    };
  }

  // =====================================================================
  // QUOTES & CHANGE ORDERS
  // =====================================================================

  Future<List<Map<String, Object?>>> _quoteItems(
      DatabaseExecutor db, String quoteId) async {
    return db.query('booking_quote_items',
        where: 'quote_id = ?', whereArgs: [quoteId], orderBy: 'rowid ASC');
  }

  Future<List<Map<String, Object?>>> getBookingQuotes(String bookingId) async {
    final db = await database;
    final quotes = await db.rawQuery('''
      SELECT q.*, u.full_name AS provider_name
      FROM booking_quotes q LEFT JOIN users u ON u.id = q.provider_user_id
      WHERE q.booking_id = ? ORDER BY q.created_at DESC
    ''', [bookingId]);
    final out = <Map<String, Object?>>[];
    for (final q in quotes) {
      final m = Map<String, Object?>.from(q);
      m['items'] = await _quoteItems(db, '${q['id']}');
      out.add(m);
    }
    return out;
  }

  Future<List<Map<String, Object?>>> getQuotesForCustomer(
      int customerUserId) async {
    final db = await database;
    final quotes = await db.rawQuery('''
      SELECT q.*, b.service_name, b.booking_number, b.status AS booking_status,
        b.scheduled_date, u.full_name AS provider_name
      FROM booking_quotes q
      JOIN bookings_v2 b ON b.id = q.booking_id
      LEFT JOIN users u ON u.id = q.provider_user_id
      WHERE b.customer_user_id = ? ORDER BY q.created_at DESC
    ''', [customerUserId]);
    final out = <Map<String, Object?>>[];
    for (final q in quotes) {
      final m = Map<String, Object?>.from(q);
      m['items'] = await _quoteItems(db, '${q['id']}');
      out.add(m);
    }
    return out;
  }

  Future<List<Map<String, Object?>>> getQuotesForProvider(
      int providerUserId) async {
    final db = await database;
    final quotes = await db.rawQuery('''
      SELECT q.*, b.service_name, b.booking_number, b.status AS booking_status,
        b.customer_name
      FROM booking_quotes q
      JOIN bookings_v2 b ON b.id = q.booking_id
      WHERE q.provider_user_id = ? ORDER BY q.created_at DESC
    ''', [providerUserId]);
    final out = <Map<String, Object?>>[];
    for (final q in quotes) {
      final m = Map<String, Object?>.from(q);
      m['items'] = await _quoteItems(db, '${q['id']}');
      out.add(m);
    }
    return out;
  }

  /// Provider submits an extra-work quote / change order for an active job.
  /// Each item: {description, quantity, unit_price}. Tax is 18%.
  Future<String?> submitBookingQuote(
      {required String bookingId,
      required int providerUserId,
      required String title,
      String? note,
      required List<Map<String, Object?>> items}) async {
    final db = await database;
    final booking = await getBookingById(bookingId);
    if (booking == null) return 'Booking not found.';
    if (_i(booking['provider_user_id']) != providerUserId) {
      return 'Only the assigned provider can submit a quote for this booking.';
    }
    if (!['ASSIGNED', 'ACCEPTED', 'ARRIVED', 'IN_PROGRESS']
        .contains('${booking['status']}')) {
      return 'Quotes can only be added while the job is active.';
    }
    if (title.trim().isEmpty) return 'Enter a quote title.';
    final clean = <Map<String, Object?>>[];
    var subtotal = 0.0;
    for (final raw in items) {
      final desc = '${raw['description'] ?? ''}'.trim();
      final qty = _d(raw['quantity'] ?? 1);
      final price = _d(raw['unit_price'] ?? 0);
      if (desc.isEmpty) continue;
      if (qty <= 0) return 'Quantity must be greater than zero.';
      if (price < 0) return 'Unit price cannot be negative.';
      final amount = double.parse((qty * price).toStringAsFixed(2));
      subtotal += amount;
      clean.add({
        'description': desc,
        'quantity': qty,
        'unit_price': price,
        'amount': amount,
      });
    }
    if (clean.isEmpty) return 'Add at least one line item with a description.';
    subtotal = double.parse(subtotal.toStringAsFixed(2));
    if (subtotal <= 0) return 'Quote total must be greater than zero.';
    final tax = double.parse((subtotal * 0.18).toStringAsFixed(2));
    final total = double.parse((subtotal + tax).toStringAsFixed(2));
    final id = newId();
    final now = _now();
    await db.transaction((txn) async {
      await txn.insert('booking_quotes', {
        'id': id,
        'booking_id': bookingId,
        'provider_user_id': providerUserId,
        'title': title.trim(),
        'note': note?.trim().isEmpty ?? true ? null : note!.trim(),
        'status': 'PENDING',
        'subtotal': subtotal,
        'tax_amount': tax,
        'total_amount': total,
        'created_at': now,
        'updated_at': now,
      });
      for (final it in clean) {
        await txn.insert('booking_quote_items', {
          'id': newId(),
          'quote_id': id,
          ...it,
        });
      }
      await txn.insert('booking_status_history', {
        'id': newId(),
        'booking_id': bookingId,
        'status': 'QUOTE_SUBMITTED',
        'note': 'Quote "${title.trim()}" for ₹${total.toStringAsFixed(2)} submitted',
        'actor_role': 'provider',
        'created_at': now,
      });
    });
    await _addSystemChatMessage(bookingId,
        'Quote submitted: ${title.trim()} — ₹${total.toStringAsFixed(2)}. Awaiting customer approval.');
    await _audit(providerUserId, 'provider', 'quote_submitted', 'quote', id,
        '₹${total.toStringAsFixed(2)} for booking $bookingId');
    await _notify(
        userId: (booking['customer_user_id'] as num?)?.toInt(),
        role: 'customer',
        title: 'Quote awaiting approval',
        body:
            '${booking['service_name']}: "${title.trim()}" for ₹${total.toStringAsFixed(2)}. Tap to approve or reject.',
        type: 'quote',
        data: bookingId);
    return null;
  }

  /// Customer approves or rejects a pending quote. Approval adds the quote
  /// total (incl. tax) to the booking's total payable amount.
  Future<String?> respondToBookingQuote(
      {required String quoteId,
      required int customerUserId,
      required bool approve,
      String? note}) async {
    final db = await database;
    final rows = await db.rawQuery(
        'SELECT q.*, b.customer_user_id AS b_customer, b.status AS b_status, b.booking_number, b.service_name, b.provider_user_id AS b_provider '
        'FROM booking_quotes q JOIN bookings_v2 b ON b.id = q.booking_id WHERE q.id = ? LIMIT 1',
        [quoteId]);
    if (rows.isEmpty) return 'Quote not found.';
    final q = rows.first;
    if (_i(q['b_customer']) != customerUserId) {
      return 'Only the booking customer can respond to this quote.';
    }
    if ('${q['status']}' != 'PENDING') {
      return 'This quote has already been ${'${q['status']}'.toLowerCase()}.';
    }
    if (['CANCELLED', 'COMPLETED', 'REJECTED'].contains('${q['b_status']}')) {
      return 'Quotes cannot be changed once the booking is ${q['b_status']}.';
    }
    final bookingId = '${q['booking_id']}';
    final now = _now();
    final total = _d(q['total_amount']);
    final tax = _d(q['tax_amount']);
    final cleanNote = (note ?? '').trim().isEmpty ? null : note!.trim();
    if (approve) {
      await db.transaction((txn) async {
        await txn.update(
            'booking_quotes',
            {
              'status': 'APPROVED',
              'responded_at': now,
              'response_note': cleanNote,
              'updated_at': now,
            },
            where: 'id = ?',
            whereArgs: [quoteId]);
        await txn.rawUpdate(
            'UPDATE bookings_v2 SET total_amount = ROUND(total_amount + ?, 2), '
            'tax_amount = ROUND(tax_amount + ?, 2), updated_at = ? WHERE id = ?',
            [total, tax, now, bookingId]);
        await txn.insert('booking_status_history', {
          'id': newId(),
          'booking_id': bookingId,
          'status': 'QUOTE_APPROVED',
          'note':
              'Quote "${q['title']}" approved — ₹${total.toStringAsFixed(2)} added to booking total',
          'actor_role': 'customer',
          'created_at': now,
        });
      });
      await _addSystemChatMessage(bookingId,
          'Quote approved: ${q['title']} (+₹${total.toStringAsFixed(2)}). Updated booking total.');
      await _audit(customerUserId, 'customer', 'quote_approved', 'quote',
          quoteId, '₹${total.toStringAsFixed(2)} added to booking $bookingId');
      final providerId = _i(q['b_provider']);
      if (providerId > 0) {
        await _notify(
            userId: providerId,
            role: 'provider',
            title: 'Quote approved',
            body:
                '${q['customer_name'] ?? 'Customer'} approved "${q['title']}" (+₹${total.toStringAsFixed(2)}) for ${q['service_name']}.',
            type: 'quote',
            data: bookingId);
      }
      await _notify(
          role: 'admin',
          title: 'Change order approved',
          body:
              '${q['booking_number']}: "${q['title']}" added ₹${total.toStringAsFixed(2)} to the booking total.',
          type: 'quote',
          data: bookingId);
    } else {
      await db.transaction((txn) async {
        await txn.update(
            'booking_quotes',
            {
              'status': 'REJECTED',
              'responded_at': now,
              'response_note': cleanNote,
              'updated_at': now,
            },
            where: 'id = ?',
            whereArgs: [quoteId]);
        await txn.insert('booking_status_history', {
          'id': newId(),
          'booking_id': bookingId,
          'status': 'QUOTE_REJECTED',
          'note': 'Quote "${q['title']}" rejected${cleanNote == null ? '' : ': $cleanNote'}',
          'actor_role': 'customer',
          'created_at': now,
        });
      });
      await _addSystemChatMessage(
          bookingId, 'Quote rejected: ${q['title']}.');
      await _audit(customerUserId, 'customer', 'quote_rejected', 'quote',
          quoteId, cleanNote ?? '');
      final providerId = _i(q['b_provider']);
      if (providerId > 0) {
        await _notify(
            userId: providerId,
            role: 'provider',
            title: 'Quote rejected',
            body:
                '"${q['title']}" was rejected for ${q['service_name']} (${q['booking_number']}).${cleanNote == null ? '' : ' Note: $cleanNote'}',
            type: 'quote',
            data: bookingId);
      }
    }
    return null;
  }

  /// Provider withdraws their own pending quote.
  Future<String?> withdrawBookingQuote(
      {required String quoteId, required int providerUserId}) async {
    final db = await database;
    final rows = await db.rawQuery(
        'SELECT q.*, b.customer_user_id AS b_customer, b.service_name '
        'FROM booking_quotes q JOIN bookings_v2 b ON b.id = q.booking_id WHERE q.id = ? LIMIT 1',
        [quoteId]);
    if (rows.isEmpty) return 'Quote not found.';
    if (_i(rows.first['provider_user_id']) != providerUserId) {
      return 'You can only withdraw your own quotes.';
    }
    if ('${rows.first['status']}' != 'PENDING') {
      return 'Only pending quotes can be withdrawn.';
    }
    final now = _now();
    await db.update(
        'booking_quotes',
        {
          'status': 'WITHDRAWN',
          'updated_at': now,
          'responded_at': now,
        },
        where: 'id = ?',
        whereArgs: [quoteId]);
    await _addSystemChatMessage('${rows.first['booking_id']}',
        'Quote withdrawn: ${rows.first['title']}.');
    await _notify(
        userId: _i(rows.first['b_customer']),
        role: 'customer',
        title: 'Quote withdrawn',
        body:
            'The provider withdrew "${rows.first['title']}" for ${rows.first['service_name']}.',
        type: 'quote',
        data: '${rows.first['booking_id']}');
    return null;
  }

  // =====================================================================
  // RECURRING BOOKINGS & AMC VISITS
  // =====================================================================

  Future<String?> createRecurringPlan(
      {required int customerUserId,
      required String serviceId,
      required String serviceName,
      required String categoryName,
      required double price,
      String? addressId,
      required String addressText,
      required String frequency,
      required String scheduledSlot,
      String? instructions,
      String? paymentMethod,
      String? startDate,
      String? amcSubscriptionId}) async {
    final db = await database;
    if (!['WEEKLY', 'MONTHLY'].contains(frequency)) {
      return 'Frequency must be WEEKLY or MONTHLY.';
    }
    if (price <= 0) return 'Plan price must be greater than zero.';
    if (serviceName.trim().isEmpty) return 'Service is required.';
    if (addressText.trim().isEmpty) return 'Service address is required.';
    if (scheduledSlot.trim().isEmpty) return 'Choose a time slot.';
    final user = await db.query('users',
        where: 'id = ? AND role = ?', whereArgs: [customerUserId, 'customer'], limit: 1);
    if (user.isEmpty) return 'Customer account not found.';
    final parsed = startDate == null ? null : DateTime.tryParse(startDate);
    final next = _dateOnly(parsed ?? DateTime.now());
    final id = newId();
    final now = _now();
    await db.insert('recurring_plans', {
      'id': id,
      'customer_user_id': customerUserId,
      'service_id': serviceId,
      'service_name': serviceName,
      'category_name': categoryName,
      'address_id': addressId,
      'address_text': addressText.trim(),
      'price': price,
      'frequency': frequency,
      'scheduled_slot': scheduledSlot,
      'instructions': instructions?.trim().isEmpty ?? true ? null : instructions!.trim(),
      'payment_method': paymentMethod ?? 'Cash on Service',
      'next_run_date': next,
      'status': 'ACTIVE',
      'amc_subscription_id': amcSubscriptionId,
      'created_at': now,
      'updated_at': now,
      'visits_generated': 0,
    });
    await _audit(customerUserId, 'customer', 'recurring_plan_created',
        'recurring_plan', id, '$serviceName • $frequency from $next');
    return null;
  }

  Future<List<Map<String, Object?>>> getRecurringPlans(int customerUserId,
      {bool includeAll = false}) async {
    final db = await database;
    final where = includeAll ? '' : 'WHERE p.customer_user_id = ?';
    return db.rawQuery('''
      SELECT p.*, u.full_name AS customer_name, u.phone AS customer_phone,
        (SELECT COUNT(*) FROM recurring_visits v WHERE v.plan_id = p.id) AS visits_total,
        (SELECT COUNT(*) FROM recurring_visits v WHERE v.plan_id = p.id AND v.status = 'BOOKED') AS visits_booked
      FROM recurring_plans p LEFT JOIN users u ON u.id = p.customer_user_id
      $where
      ORDER BY p.created_at DESC
    ''', includeAll ? const [] : [customerUserId]);
  }

  Future<List<Map<String, Object?>>> getRecurringVisits(String planId) async {
    return (await database).rawQuery('''
      SELECT v.*, b.booking_number, b.status AS booking_status
      FROM recurring_visits v LEFT JOIN bookings_v2 b ON b.id = v.booking_id
      WHERE v.plan_id = ? ORDER BY v.due_date DESC, v.created_at DESC
    ''', [planId]);
  }

  Future<String?> setRecurringPlanStatus(
      {required String planId,
      required int customerUserId,
      required String status}) async {
    final db = await database;
    if (!['ACTIVE', 'PAUSED', 'CANCELLED'].contains(status)) {
      return 'Unsupported plan status.';
    }
    final rows = await db.query('recurring_plans',
        where: 'id = ?', whereArgs: [planId], limit: 1);
    if (rows.isEmpty) return 'Recurring plan not found.';
    final plan = rows.first;
    if (_i(plan['customer_user_id']) != customerUserId) {
      return 'You can only manage your own recurring plans.';
    }
    if ('${plan['status']}' == 'CANCELLED') {
      return 'This plan is already cancelled.';
    }
    if (status == 'CANCELLED' && '${plan['amc_subscription_id'] ?? ''}'.isNotEmpty) {
      await db.update('amc_subscriptions', {'status': 'CANCELLED'},
          where: 'id = ?', whereArgs: [plan['amc_subscription_id']]);
    }
    await db.update(
        'recurring_plans',
        {
          'status': status,
          'updated_at': _now(),
        },
        where: 'id = ?',
        whereArgs: [planId]);
    await _audit(customerUserId, 'customer', 'recurring_plan_$status',
        'recurring_plan', planId, '${plan['service_name']} → $status');
    return null;
  }

  /// Skips the upcoming visit and moves the schedule forward by one cycle.
  Future<String?> skipNextRecurringVisit(
      {required String planId, required int customerUserId}) async {
    final db = await database;
    final rows = await db.query('recurring_plans',
        where: 'id = ?', whereArgs: [planId], limit: 1);
    if (rows.isEmpty) return 'Recurring plan not found.';
    final plan = rows.first;
    if (_i(plan['customer_user_id']) != customerUserId) {
      return 'You can only manage your own recurring plans.';
    }
    if ('${plan['status']}' != 'ACTIVE') {
      return 'Only active plans can skip a visit.';
    }
    final due = DateTime.tryParse('${plan['next_run_date']}');
    if (due == null) return 'Plan has an invalid schedule date.';
    final next = _dateOnly(_advanceFrequency(due, '${plan['frequency']}'));
    final now = _now();
    await db.transaction((txn) async {
      await txn.insert('recurring_visits', {
        'id': newId(),
        'plan_id': planId,
        'booking_id': null,
        'due_date': _dateOnly(due),
        'status': 'SKIPPED',
        'created_at': now,
      });
      await txn.update(
          'recurring_plans',
          {
            'next_run_date': next,
            'updated_at': now,
          },
          where: 'id = ?',
          whereArgs: [planId]);
    });
    await _audit(customerUserId, 'customer', 'recurring_visit_skipped',
        'recurring_plan', planId, 'Skipped ${_dateOnly(due)}; next $next');
    return null;
  }

  /// Creates real bookings for every ACTIVE recurring plan whose next run date
  /// is on/before [asOfDate] (defaults to today), then advances the schedule.
  /// Returns the number of bookings generated.
  Future<int> generateDueRecurringBookings(
      {String? asOfDate, int? customerUserId}) async {
    final db = await database;
    final today = _dateOnly(DateTime.now());
    final asOf = (asOfDate == null || asOfDate.isEmpty) ? today : asOfDate;
    final plans = await db.rawQuery('''
      SELECT p.*, u.full_name, u.phone FROM recurring_plans p
      LEFT JOIN users u ON u.id = p.customer_user_id
      WHERE p.status = 'ACTIVE' AND p.next_run_date <= ?
        ${customerUserId == null ? '' : 'AND p.customer_user_id = ?'}
      ORDER BY p.next_run_date ASC
    ''', [asOf, if (customerUserId != null) customerUserId]);
    var generated = 0;
    for (final plan in plans) {
      final customerId = _i(plan['customer_user_id']);
      final customerName = '${plan['full_name'] ?? 'Servia Customer'}';
      final customerPhone = '${plan['phone'] ?? ''}';
      if (customerId <= 0) continue;
      final parsedNext = DateTime.tryParse('${plan['next_run_date']}');
      if (parsedNext == null) continue;
      var next = parsedNext;
      var guard = 0;
      while (_dateOnly(next).compareTo(asOf) <= 0 && guard < 12) {
        guard++;
        final dueDate = _dateOnly(next);
        final price = _d(plan['price']);
        final tax = double.parse((price * 0.18).toStringAsFixed(2));
        final total = double.parse((price + tax).toStringAsFixed(2));
        final bookingId = await createBookingV2(
          customerUserId: customerId,
          customerName: customerName,
          customerPhone: customerPhone,
          serviceId: '${plan['service_id'] ?? ''}',
          serviceName: '${plan['service_name']}',
          categoryName: '${plan['category_name']}',
          price: price,
          discountAmount: 0,
          taxAmount: tax,
          totalAmount: total,
          addressId: plan['address_id'] as String?,
          addressText: '${plan['address_text']}',
          scheduledDate: dueDate,
          scheduledSlot: '${plan['scheduled_slot']}',
          instructions: plan['instructions'] as String?,
          paymentMethod: (plan['payment_method'] as String?) ?? 'Cash on Service',
        );
        final now = _now();
        await db.transaction((txn) async {
          await txn.update(
              'bookings_v2',
              {
                'recurring_plan_id': plan['id'],
                'amc_subscription_id': plan['amc_subscription_id'],
              },
              where: 'id = ?',
              whereArgs: [bookingId]);
          await txn.insert('recurring_visits', {
            'id': newId(),
            'plan_id': plan['id'],
            'booking_id': bookingId,
            'due_date': dueDate,
            'status': 'BOOKED',
            'created_at': now,
          });
          await txn.update(
              'recurring_plans',
              {
                'visits_generated': _i(plan['visits_generated']) + guard,
                'last_run_at': now,
              },
              where: 'id = ?',
              whereArgs: [plan['id']]);
        });
        generated++;
        next = _advanceFrequency(next, '${plan['frequency']}');
      }
      if (guard > 0) {
        await db.update(
            'recurring_plans',
            {
              'next_run_date': _dateOnly(next),
              'updated_at': _now(),
            },
            where: 'id = ?',
            whereArgs: [plan['id']]);
      }
    }
    return generated;
  }

  // =====================================================================
  // DISPUTE CENTRE
  // =====================================================================

  Future<List<Map<String, Object?>>> getDisputes(
      {int? customerUserId, int? providerUserId, String? status}) async {
    final db = await database;
    final where = <String>[];
    final args = <Object?>[];
    if (customerUserId != null) {
      where.add('d.customer_user_id = ?');
      args.add(customerUserId);
    }
    if (providerUserId != null) {
      where.add('d.provider_user_id = ?');
      args.add(providerUserId);
    }
    if (status != null && status.isNotEmpty) {
      where.add('d.status = ?');
      args.add(status);
    }
    final rows = await db.rawQuery('''
      SELECT d.*, b.service_name, b.booking_number, b.status AS booking_status,
        b.total_amount AS booking_total, b.scheduled_date,
        cu.full_name AS customer_name, pu.full_name AS provider_name,
        (SELECT COUNT(*) FROM dispute_messages m WHERE m.dispute_id = d.id) AS message_count
      FROM disputes d
      LEFT JOIN bookings_v2 b ON b.id = d.booking_id
      LEFT JOIN users cu ON cu.id = d.customer_user_id
      LEFT JOIN users pu ON pu.id = d.provider_user_id
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
      ORDER BY d.created_at DESC
    ''', args);
    return rows;
  }

  Future<Map<String, Object?>?> getDisputeById(String id) async {
    final rows = await getDisputes();
    for (final r in rows) {
      if ('${r['id']}' == id) return r;
    }
    return null;
  }

  Future<List<Map<String, Object?>>> getDisputeMessages(String disputeId) async {
    return (await database).rawQuery('''
      SELECT m.*, u.full_name AS sender_name
      FROM dispute_messages m LEFT JOIN users u ON u.id = m.sender_user_id
      WHERE m.dispute_id = ? ORDER BY m.created_at ASC, m.rowid ASC
    ''', [disputeId]);
  }

  Future<String?> raiseDispute(
      {required String bookingId,
      required int customerUserId,
      required String category,
      required String title,
      required String description,
      String? evidencePath}) async {
    final db = await database;
    final booking = await getBookingById(bookingId);
    if (booking == null) return 'Booking not found.';
    if (_i(booking['customer_user_id']) != customerUserId) {
      return 'You can only raise a dispute for your own booking.';
    }
    if (title.trim().isEmpty) return 'Enter a short dispute title.';
    if (description.trim().length < 10) {
      return 'Describe the issue in at least 10 characters.';
    }
    final open = await db.query('disputes',
        where:
            "booking_id = ? AND status IN ('OPEN','UNDER_REVIEW')",
        whereArgs: [bookingId],
        limit: 1);
    if (open.isNotEmpty) {
      return 'This booking already has an open dispute.';
    }
    final id = newId();
    final now = _now();
    final providerId = (booking['provider_user_id'] as num?)?.toInt();
    await db.transaction((txn) async {
      await txn.insert('disputes', {
        'id': id,
        'booking_id': bookingId,
        'customer_user_id': customerUserId,
        'provider_user_id': providerId,
        'category': category.trim().isEmpty ? 'Other' : category.trim(),
        'title': title.trim(),
        'description': description.trim(),
        'evidence_path':
            evidencePath?.trim().isEmpty ?? true ? null : evidencePath!.trim(),
        'status': 'OPEN',
        'created_at': now,
        'updated_at': now,
      });
      await txn.insert('dispute_messages', {
        'id': newId(),
        'dispute_id': id,
        'sender_user_id': customerUserId,
        'sender_role': 'customer',
        'message': description.trim(),
        'attachment_path':
            evidencePath?.trim().isEmpty ?? true ? null : evidencePath!.trim(),
        'created_at': now,
      });
      await txn.insert('booking_status_history', {
        'id': newId(),
        'booking_id': bookingId,
        'status': 'DISPUTE_RAISED',
        'note': 'Dispute raised: ${title.trim()} ($category)',
        'actor_role': 'customer',
        'created_at': now,
      });
    });
    await _addSystemChatMessage(
        bookingId, 'Dispute raised: ${title.trim()}. Support will review it.');
    await _audit(customerUserId, 'customer', 'dispute_raised', 'dispute', id,
        '${title.trim()} for booking $bookingId');
    await _notify(
        role: 'admin',
        title: 'New dispute raised',
        body:
            '${booking['booking_number']} • ${booking['service_name']}: ${title.trim()} (${category.trim()})',
        type: 'dispute',
        data: id);
    if (providerId != null) {
      await _notify(
          userId: providerId,
          role: 'provider',
          title: 'Dispute raised on a job',
          body:
              '${booking['booking_number']} • ${booking['service_name']}: ${title.trim()}. You can respond in the dispute centre.',
          type: 'dispute',
          data: id);
    }
    return null;
  }

  Future<String?> addDisputeMessage(
      {required String disputeId,
      required int senderUserId,
      required String senderRole,
      required String message,
      String? attachmentPath}) async {
    final db = await database;
    final rows = await db.query('disputes',
        where: 'id = ?', whereArgs: [disputeId], limit: 1);
    if (rows.isEmpty) return 'Dispute not found.';
    final d = rows.first;
    if (['RESOLVED', 'REJECTED', 'WITHDRAWN'].contains('${d['status']}')) {
      return 'This dispute is closed.';
    }
    if (senderRole == 'customer' && _i(d['customer_user_id']) != senderUserId) {
      return 'You can only reply to your own disputes.';
    }
    if (senderRole == 'provider' &&
        _i(d['provider_user_id']) != senderUserId &&
        _i(d['provider_user_id']) != 0) {
      return 'You can only reply to disputes on your jobs.';
    }
    final text = message.trim();
    if (text.isEmpty) return 'Enter a message.';
    final now = _now();
    await db.transaction((txn) async {
      await txn.insert('dispute_messages', {
        'id': newId(),
        'dispute_id': disputeId,
        'sender_user_id': senderUserId,
        'sender_role': senderRole,
        'message': text,
        'attachment_path':
            attachmentPath?.trim().isEmpty ?? true ? null : attachmentPath!.trim(),
        'created_at': now,
      });
      await txn.rawUpdate(
          "UPDATE disputes SET updated_at = ?, provider_response = CASE WHEN ? = 'provider' THEN ? ELSE provider_response END WHERE id = ?",
          [now, senderRole, text, disputeId]);
    });
    await _audit(senderUserId, senderRole, 'dispute_message', 'dispute',
        disputeId, text.length > 120 ? '${text.substring(0, 120)}…' : text);
    final custId = (d['customer_user_id'] as num?)?.toInt();
    final provId = (d['provider_user_id'] as num?)?.toInt();
    final preview = text.length > 80 ? '${text.substring(0, 80)}…' : text;
    if (senderRole != 'customer' && custId != null) {
      await _notify(
          userId: custId,
          role: 'customer',
          title: senderRole == 'admin'
              ? 'Dispute update from support'
              : 'Provider replied to dispute',
          body: '${d['title']}: $preview',
          type: 'dispute',
          data: disputeId);
    }
    if (senderRole != 'provider' && provId != null) {
      await _notify(
          userId: provId,
          role: 'provider',
          title: senderRole == 'admin'
              ? 'Dispute update from support'
              : 'Customer replied to dispute',
          body: '${d['title']}: $preview',
          type: 'dispute',
          data: disputeId);
    }
    if (senderRole != 'admin') {
      await _notify(
          role: 'admin',
          title: 'Dispute reply',
          body: '${d['title']}: $preview',
          type: 'dispute',
          data: disputeId);
    }
    return null;
  }

  /// Admin moves an open dispute to UNDER_REVIEW (or back to OPEN).
  Future<String?> updateDisputeStatus(
      {required String disputeId,
      required int adminUserId,
      required String status,
      String? note}) async {
    final db = await database;
    if (!await _isAdmin(db, adminUserId)) {
      return 'Only an administrator can update disputes.';
    }
    if (!['OPEN', 'UNDER_REVIEW'].contains(status)) {
      return 'Status must be OPEN or UNDER_REVIEW.';
    }
    final rows = await db.query('disputes',
        where: 'id = ?', whereArgs: [disputeId], limit: 1);
    if (rows.isEmpty) return 'Dispute not found.';
    if (!['OPEN', 'UNDER_REVIEW'].contains('${rows.first['status']}')) {
      return 'This dispute is already closed.';
    }
    final now = _now();
    await db.update(
        'disputes', {'status': status, 'updated_at': now},
        where: 'id = ?', whereArgs: [disputeId]);
    if (note != null && note.trim().isNotEmpty) {
      await db.insert('dispute_messages', {
        'id': newId(),
        'dispute_id': disputeId,
        'sender_user_id': adminUserId,
        'sender_role': 'admin',
        'message': note.trim(),
        'created_at': now,
      });
    }
    await _audit(adminUserId, 'admin', 'dispute_$status', 'dispute',
        disputeId, note ?? '');
    final custId = (rows.first['customer_user_id'] as num?)?.toInt();
    if (custId != null) {
      await _notify(
          userId: custId,
          role: 'customer',
          title: status == 'UNDER_REVIEW'
              ? 'Dispute under review'
              : 'Dispute reopened',
          body:
              '${rows.first['title']} is now ${status.replaceAll('_', ' ').toLowerCase()}.${(note ?? '').trim().isEmpty ? '' : ' Note: ${note!.trim()}'}',
          type: 'dispute',
          data: disputeId);
    }
    return null;
  }

  /// Admin resolves a dispute.
  /// [resolutionType] = REFUND | WALLET_CREDIT | NO_ACTION.
  /// REFUND creates an approved demo refund when a successful non-wallet
  /// payment exists, otherwise it falls back to wallet credit.
  Future<String?> resolveDispute(
      {required String disputeId,
      required int adminUserId,
      required String resolutionType,
      required double amount,
      required String note}) async {
    final db = await database;
    if (!await _isAdmin(db, adminUserId)) {
      return 'Only an administrator can resolve disputes.';
    }
    var type = resolutionType.toUpperCase();
    if (!['REFUND', 'WALLET_CREDIT', 'NO_ACTION'].contains(type)) {
      return 'Unsupported resolution type.';
    }
    final rows = await db.query('disputes',
        where: 'id = ?', whereArgs: [disputeId], limit: 1);
    if (rows.isEmpty) return 'Dispute not found.';
    final d = rows.first;
    if (!['OPEN', 'UNDER_REVIEW'].contains('${d['status']}')) {
      return 'This dispute is already ${'${d['status']}'.toLowerCase()}.';
    }
    if (note.trim().isEmpty) return 'Add a resolution note for the customer.';
    final booking = await getBookingById('${d['booking_id']}');
    if (booking == null) return 'Booking not found.';
    final bookingTotal = _d(booking['total_amount']);
    final customerId = _i(d['customer_user_id']);
    var money = double.parse(amount.toStringAsFixed(2));
    if (type == 'NO_ACTION') {
      money = 0;
    } else {
      if (money <= 0) return 'Enter a resolution amount greater than zero.';
      if (money > bookingTotal + 0.005) {
        return 'Amount cannot exceed the booking total of ₹${bookingTotal.toStringAsFixed(2)}.';
      }
      if (customerId <= 0) return 'Dispute has no linked customer.';
    }
    final now = _now();
    String? refundId;
    var fallbackNote = '';
    if (type == 'REFUND') {
      final pays = await db.query('demo_payments',
          where:
              "booking_id = ? AND status = 'SUCCESS' AND method != 'Demo Wallet'",
          whereArgs: [booking['id']],
          orderBy: 'created_at DESC',
          limit: 1);
      if (pays.isNotEmpty) {
        final pay = pays.first;
        final payAmount = _d(pay['amount']);
        if (money > payAmount) money = payAmount;
        refundId = newId();
        await db.insert('demo_refunds', {
          'id': refundId,
          'payment_id': pay['id'],
          'amount': money,
          'reason': 'Dispute: ${d['title']}',
          'status': 'APPROVED',
          'admin_note': note.trim(),
          'created_at': now,
          'updated_at': now,
        });
      } else {
        type = 'WALLET_CREDIT';
        fallbackNote =
            ' No online payment was found for this booking, so the amount was credited to the Servia wallet.';
      }
    }
    if (type == 'WALLET_CREDIT') {
      final creditId = newId();
      await db.insert('demo_payments', {
        'id': creditId,
        'booking_id': 'wallet:$customerId',
        'amount': money,
        'method': 'Wallet credit (dispute)',
        'status': 'SUCCESS',
        'reference': 'SERVIA-CREDIT-${creditId.substring(0, 8).toUpperCase()}',
        'created_at': now,
        'note': 'DEMO ONLY dispute wallet credit for ${d['title']}.',
      });
    }
    final resolutionNote = '${note.trim()}$fallbackNote';
    await db.transaction((txn) async {
      await txn.update(
          'disputes',
          {
            'status': 'RESOLVED',
            'resolution_type': type,
            'resolution_amount': money,
            'resolution_note': resolutionNote,
            'refund_id': refundId,
            'resolved_at': now,
            'resolved_by': adminUserId,
            'updated_at': now,
          },
          where: 'id = ?',
          whereArgs: [disputeId]);
      await txn.insert('dispute_messages', {
        'id': newId(),
        'dispute_id': disputeId,
        'sender_user_id': adminUserId,
        'sender_role': 'admin',
        'message': type == 'NO_ACTION'
            ? 'Dispute closed with no monetary action. ${note.trim()}'
            : 'Dispute resolved — ${type == 'REFUND' ? 'refund' : 'wallet credit'} of ₹${money.toStringAsFixed(2)} approved. $resolutionNote',
        'created_at': now,
      });
      await txn.insert('booking_status_history', {
        'id': newId(),
        'booking_id': '${d['booking_id']}',
        'status': 'DISPUTE_RESOLVED',
        'note': type == 'NO_ACTION'
            ? 'Dispute resolved: no action'
            : 'Dispute resolved: $type ₹${money.toStringAsFixed(2)}',
        'actor_role': 'admin',
        'created_at': now,
      });
    });
    await _addSystemChatMessage(
        '${d['booking_id']}',
        type == 'NO_ACTION'
            ? 'Dispute resolved by support: no monetary action.'
            : 'Dispute resolved by support: ${type == 'REFUND' ? 'refund' : 'wallet credit'} of ₹${money.toStringAsFixed(2)}.');
    await _audit(adminUserId, 'admin', 'dispute_resolved', 'dispute',
        disputeId, '$type ₹${money.toStringAsFixed(2)} • $resolutionNote');
    final body = type == 'NO_ACTION'
        ? 'Your dispute "${d['title']}" was reviewed and closed with no monetary action.'
        : type == 'REFUND'
            ? 'Your dispute "${d['title']}" was resolved with a refund of ₹${money.toStringAsFixed(2)} (approved).'
            : 'Your dispute "${d['title']}" was resolved with a wallet credit of ₹${money.toStringAsFixed(2)}.';
    if (customerId > 0) {
      await _notify(
          userId: customerId,
          role: 'customer',
          title: 'Dispute resolved',
          body: '$body Note: $resolutionNote',
          type: 'dispute',
          data: disputeId);
    }
    final provId = (d['provider_user_id'] as num?)?.toInt();
    if (provId != null) {
      await _notify(
          userId: provId,
          role: 'provider',
          title: 'Dispute resolved',
          body:
              'Dispute on ${booking['booking_number']} (${d['title']}) was resolved: ${type.replaceAll('_', ' ').toLowerCase()}${type == 'NO_ACTION' ? '' : ' ₹${money.toStringAsFixed(2)}'}.',
          type: 'dispute',
          data: disputeId);
    }
    return null;
  }

  /// Admin closes a dispute without any monetary resolution.
  Future<String?> rejectDispute(
      {required String disputeId,
      required int adminUserId,
      required String note}) async {
    final db = await database;
    if (!await _isAdmin(db, adminUserId)) {
      return 'Only an administrator can reject disputes.';
    }
    if (note.trim().isEmpty) return 'Add a note explaining the decision.';
    final rows = await db.query('disputes',
        where: 'id = ?', whereArgs: [disputeId], limit: 1);
    if (rows.isEmpty) return 'Dispute not found.';
    if (!['OPEN', 'UNDER_REVIEW'].contains('${rows.first['status']}')) {
      return 'This dispute is already closed.';
    }
    final now = _now();
    await db.transaction((txn) async {
      await txn.update(
          'disputes',
          {
            'status': 'REJECTED',
            'resolution_type': 'NO_ACTION',
            'resolution_amount': 0,
            'resolution_note': note.trim(),
            'resolved_at': now,
            'resolved_by': adminUserId,
            'updated_at': now,
          },
          where: 'id = ?',
          whereArgs: [disputeId]);
      await txn.insert('dispute_messages', {
        'id': newId(),
        'dispute_id': disputeId,
        'sender_user_id': adminUserId,
        'sender_role': 'admin',
        'message': 'Dispute closed: ${note.trim()}',
        'created_at': now,
      });
    });
    await _audit(adminUserId, 'admin', 'dispute_rejected', 'dispute',
        disputeId, note.trim());
    final custId = (rows.first['customer_user_id'] as num?)?.toInt();
    if (custId != null) {
      await _notify(
          userId: custId,
          role: 'customer',
          title: 'Dispute closed',
          body: 'Your dispute "${rows.first['title']}" was closed. Note: ${note.trim()}',
          type: 'dispute',
          data: disputeId);
    }
    return null;
  }

  Future<String?> withdrawDispute(
      {required String disputeId, required int customerUserId}) async {
    final db = await database;
    final rows = await db.query('disputes',
        where: 'id = ?', whereArgs: [disputeId], limit: 1);
    if (rows.isEmpty) return 'Dispute not found.';
    if (_i(rows.first['customer_user_id']) != customerUserId) {
      return 'You can only withdraw your own disputes.';
    }
    if (!['OPEN', 'UNDER_REVIEW'].contains('${rows.first['status']}')) {
      return 'This dispute is already closed.';
    }
    final now = _now();
    await db.update(
        'disputes',
        {
          'status': 'WITHDRAWN',
          'updated_at': now,
          'resolved_at': now,
        },
        where: 'id = ?',
        whereArgs: [disputeId]);
    await db.insert('dispute_messages', {
      'id': newId(),
      'dispute_id': disputeId,
      'sender_user_id': customerUserId,
      'sender_role': 'system',
      'message': 'Dispute withdrawn by customer.',
      'created_at': now,
    });
    await _audit(customerUserId, 'customer', 'dispute_withdrawn', 'dispute',
        disputeId, '');
    await _notify(
        role: 'admin',
        title: 'Dispute withdrawn',
        body: '${rows.first['title']} was withdrawn by the customer.',
        type: 'dispute',
        data: disputeId);
    return null;
  }
}
