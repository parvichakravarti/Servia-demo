part of 'servia_database.dart';

/// Ops & growth helpers (V4): rich chat/notification helpers, smarter dispatch
/// simulation, Demo Studio backup tooling, ops scorecards, SLA queues and CSV
/// exports. Implemented as an extension in the same library.

const _kNotificationTypes = <String>[
  'booking',
  'chat',
  'payment',
  'refund',
  'support',
  'kyc',
  'quote',
  'dispute',
  'payout',
  'dispatch',
  'account',
  'general',
];

Map<String, Object?> _simulatedDistance(String addressText) {
  final hash = addressText
      .toLowerCase()
      .codeUnits
      .fold<int>(0, (a, c) => (a * 31 + c) & 0x7fffffff);
  final km = double.parse((2.0 + (hash % 55) / 10.0).toStringAsFixed(1));
  return {'distance_km': km, 'eta_minutes': (km * 4).round() + 8};
}

String _csvCell(Object? value) {
  final s = value == null ? '' : '$value';
  if (s.contains(',') || s.contains('"') || s.contains('\n') || s.contains('\r')) {
    return '"${s.replaceAll('"', '""')}"';
  }
  return s;
}

String _csvRows(List<String> headers, List<List<Object?>> rows) {
  final b = StringBuffer()..writeln(headers.map(_csvCell).join(','));
  for (final r in rows) {
    b.writeln(r.map(_csvCell).join(','));
  }
  return b.toString();
}

extension ServiaOpsDatabase on ServiaDatabase {
  // =====================================================================
  // NOTIFICATION PREFERENCES / UNREAD COUNTS
  // =====================================================================

  Future<Map<String, bool>> getNotificationPreferences(int userId) async {
    final rows = await (await database).query('notification_preferences',
        where: 'user_id = ?', whereArgs: [userId]);
    final out = <String, bool>{for (final t in _kNotificationTypes) t: true};
    for (final r in rows) {
      out['${r['type']}'] = _i(r['enabled']) == 1;
    }
    return out;
  }

  Future<void> setNotificationPreference(
      {required int userId,
      required String type,
      required bool enabled}) async {
    final now = _now();
    await (await database).insert(
        'notification_preferences',
        {
          'user_id': userId,
          'type': type,
          'enabled': enabled ? 1 : 0,
          'updated_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> getUnreadNotificationCount(int userId) async {
    final rows = await (await database).rawQuery(
        'SELECT COUNT(*) AS c FROM notifications_v2 WHERE user_id = ? AND is_read = 0',
        [userId]);
    return rows.isEmpty ? 0 : _i(rows.first['c']);
  }

  /// Unread chat messages across all conversations the user takes part in.
  Future<int> getUnreadMessageCount(int userId) async {
    final rows = await (await database).rawQuery('''
      SELECT COUNT(*) AS c FROM chat_messages m
      JOIN chat_conversations c ON c.id = m.conversation_id
      WHERE (c.customer_user_id = ? OR c.provider_user_id = ?)
        AND m.sender_user_id IS NOT NULL AND m.sender_user_id != ?
        AND m.is_read = 0
    ''', [userId, userId, userId]);
    return rows.isEmpty ? 0 : _i(rows.first['c']);
  }

  // =====================================================================
  // SMARTER DISPATCH
  // =====================================================================

  Future<int> getDispatchTimeoutMinutes() async {
    final v = int.tryParse((await getSetting('dispatch_accept_timeout_minutes')) ?? '');
    return (v == null || v <= 0) ? 10 : v;
  }

  Future<void> setDispatchTimeoutMinutes(int minutes) async {
    await setSetting('dispatch_accept_timeout_minutes', '${minutes.clamp(1, 240)}');
  }

  /// Ranks every provider for a booking using skill match, service area,
  /// simulated distance/ETA, rating, current workload and weekly availability.
  /// Providers already busy in the same slot receive a strong penalty (not a
  /// hard exclusion) so a job is still covered when nobody else is free.
  Future<Map<String, Object?>> _rankDispatchCandidates(String bookingId,
      {int? excludeProviderUserId}) async {
    final db = await database;
    final booking = await getBookingById(bookingId);
    if (booking == null) {
      return {
        'error': 'Booking not found.',
        'candidates': <Map<String, Object?>>[],
      };
    }
    final providers = await db.rawQuery('''
      SELECT u.id AS user_id, u.full_name, u.phone, p.rating, p.service_area,
        p.verification_status, p.is_available, p.experience_years,
        (SELECT COUNT(*) FROM bookings_v2 b WHERE b.provider_user_id = u.id
           AND b.status IN ('ASSIGNED','ACCEPTED','ARRIVED','IN_PROGRESS')) AS workload,
        (SELECT COUNT(*) FROM bookings_v2 b WHERE b.provider_user_id = u.id
           AND b.id != ? AND b.status IN ('ASSIGNED','ACCEPTED','ARRIVED','IN_PROGRESS')
           AND b.scheduled_date = ? AND b.scheduled_slot = ?) AS conflicts
      FROM users u LEFT JOIN provider_profiles p ON p.user_id = u.id
      WHERE u.role = 'provider' AND u.is_active = 1 AND u.is_blocked = 0
      ORDER BY u.id ASC
    ''', [bookingId, booking['scheduled_date'], booking['scheduled_slot']]);
    final dist = _simulatedDistance('${booking['address_text'] ?? ''}');
    final km = _d(dist['distance_km']);
    final eta = _i(dist['eta_minutes']);
    final date = DateTime.tryParse('${booking['scheduled_date']}') ?? DateTime.now();
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final day = days[date.weekday - 1];
    final area = '${booking['address_text'] ?? ''}'.toLowerCase();
    final candidates = <Map<String, Object?>>[];
    for (final p in providers) {
      final pid = _i(p['user_id']);
      final reasons = <String>[];
      final approved = '${p['verification_status']}' == 'APPROVED';
      final online = _i(p['is_available']) == 1;
      final eligible = approved && online;
      final excluded = pid == excludeProviderUserId;
      final skills = await db.query('provider_skills',
          where: 'provider_user_id = ? AND (category = ? OR service_name = ?)',
          whereArgs: [pid, booking['category_name'], booking['service_name']]);
      final skillMatch = skills.isNotEmpty;
      final areas = await db.query('provider_service_areas',
          where: 'provider_user_id = ?', whereArgs: [pid]);
      final areaNames = [
        '${p['service_area'] ?? ''}',
        ...areas.map((a) => '${a['area_name'] ?? ''}'),
      ].where((a) => a.trim().length >= 3).map((a) => a.toLowerCase()).toList();
      final areaMatch = areaNames.any(area.contains);
      final availRows = await db.query('provider_availability',
          where: 'provider_user_id = ?', whereArgs: [pid]);
      final availForDay =
          availRows.where((r) => '${r['day_of_week']}' == day).toList();
      bool? availDay;
      if (availForDay.isNotEmpty) {
        availDay = _i(availForDay.first['is_available']) == 1;
      }
      final conflicts = _i(p['conflicts']);
      final workload = _i(p['workload']);
      final rating = _d(p['rating']);
      if (!approved) reasons.add('KYC not approved');
      if (!online) reasons.add('Offline');
      if (eligible) {
        reasons.add(skillMatch ? 'Skill match' : 'No matching skill listed');
      }
      if (areaMatch) reasons.add('Serves this area');
      if (availDay == true) reasons.add('Available on $day');
      if (availDay == false) reasons.add('Not available on $day');
      if (conflicts > 0) reasons.add('Schedule clash at this slot');
      if (workload > 0) {
        reasons.add('$workload active job${workload == 1 ? '' : 's'}');
      }
      if (excluded) reasons.add('Excluded (previous decline/timeout)');
      var score = 0.0;
      score += rating.clamp(0, 5) * 6;
      if (skillMatch) score += 40;
      if (areaMatch) score += 15;
      score -= km * 2.0;
      score -= workload * 6;
      if (conflicts > 0) score -= 45;
      if (availDay == true) score += 4;
      if (availDay == false) score -= 12;
      score = double.parse(score.toStringAsFixed(2));
      candidates.add({
        'provider_user_id': pid,
        'full_name': p['full_name'],
        'rating': rating,
        'workload': workload,
        'skill_match': skillMatch,
        'area_match': areaMatch,
        'availability': availDay == null
            ? 'unscheduled'
            : (availDay ? 'available' : 'unavailable'),
        'conflicts': conflicts,
        'distance_km': km,
        'eta_minutes': eta,
        'score': score,
        'eligible': eligible,
        'excluded': excluded,
        'reasons': reasons,
      });
    }
    candidates.sort((a, b) {
      if (a['eligible'] != b['eligible']) {
        return a['eligible'] == true ? -1 : 1;
      }
      if (a['excluded'] != b['excluded']) {
        return a['excluded'] == true ? 1 : -1;
      }
      final c = _d(b['score']).compareTo(_d(a['score']));
      if (c != 0) return c;
      final w = _i(a['workload']).compareTo(_i(b['workload']));
      if (w != 0) return w;
      final r = _d(b['rating']).compareTo(_d(a['rating']));
      if (r != 0) return r;
      return _i(a['provider_user_id']).compareTo(_i(b['provider_user_id']));
    });
    return {
      'booking': booking,
      'candidates': candidates,
      'distance_km': km,
      'eta_minutes': eta,
      'excludedProviderUserId': excludeProviderUserId,
    };
  }

  /// Read-only preview of the ranked dispatch queue for a booking.
  Future<Map<String, Object?>> simulateDispatchPreview(String bookingId,
      {int? excludeProviderUserId}) {
    return _rankDispatchCandidates(bookingId,
        excludeProviderUserId: excludeProviderUserId);
  }

  /// Expires ASSIGNED offers whose acceptance deadline has passed, returns the
  /// booking to the pool and auto-assigns the next best provider (excluding the
  /// timed-out one). Returns how many assignments timed out.
  Future<int> processDispatchTimeouts({String? nowIso}) async {
    final db = await database;
    final now = nowIso ?? _now();
    final rows = await db.rawQuery('''
      SELECT a.id AS assignment_id, a.booking_id, a.provider_user_id, a.accept_deadline
      FROM booking_assignments a JOIN bookings_v2 b ON b.id = a.booking_id
      WHERE a.assignment_status = 'ASSIGNED' AND a.accept_deadline IS NOT NULL
        AND a.accept_deadline < ? AND b.status = 'ASSIGNED'
        AND b.provider_user_id = a.provider_user_id
    ''', [now]);
    var count = 0;
    for (final r in rows) {
      final bookingId = '${r['booking_id']}';
      final providerId = _i(r['provider_user_id']);
      final booking = await getBookingById(bookingId);
      if (booking == null) continue;
      final t = _now();
      await db.transaction((txn) async {
        await txn.update(
            'booking_assignments',
            {
              'assignment_status': 'TIMED_OUT',
              'rejection_reason': 'Accept timeout',
              'updated_at': t,
            },
            where: 'id = ?',
            whereArgs: [r['assignment_id']]);
        await txn.update(
            'bookings_v2',
            {
              'status': 'REQUESTED',
              'provider_user_id': null,
              'provider_name': null,
              'reject_reason': 'Provider did not accept in time',
              'updated_at': t,
            },
            where: 'id = ?',
            whereArgs: [bookingId]);
        await txn.update('bookings', {'status': 'REQUESTED'},
            where: 'id = ?', whereArgs: [bookingId]);
        await txn.insert('booking_status_history', {
          'id': newId(),
          'booking_id': bookingId,
          'status': 'REQUESTED',
          'note':
              'Assignment timed out — provider did not accept in time. Finding another professional.',
          'actor_role': 'system',
          'created_at': t,
        });
      });
      await _audit(providerId, 'system', 'dispatch_timeout', 'booking',
          bookingId, 'Assignment ${r['assignment_id']} expired');
      await _notify(
          userId: providerId,
          role: 'provider',
          title: 'Job offer expired',
          body:
              '${booking['service_name']} (${booking['booking_number']}) was reassigned because the offer was not accepted in time.',
          type: 'dispatch',
          data: bookingId);
      final custId = (booking['customer_user_id'] as num?)?.toInt();
      if (custId != null) {
        await _notify(
            userId: custId,
            role: 'customer',
            title: 'Finding a new provider',
            body:
                'Your booking ${booking['booking_number']} is being matched with another professional.',
            type: 'dispatch',
            data: bookingId);
      }
      final replacement = await autoAssignProvider(bookingId,
          excludeProviderUserId: providerId);
      if (replacement == null) {
        await _notify(
            role: 'admin',
            title: 'Job needs reassignment',
            body:
                '${booking['service_name']} (${booking['booking_number']}) timed out and no alternative provider is available.',
            type: 'dispatch',
            data: bookingId);
      }
      count++;
    }
    return count;
  }

  // =====================================================================
  // DEMO STUDIO: DEMO DATA + BACKUP/RESTORE
  // =====================================================================

  static const demoPassword = 'Demo@123';

  static const demoAccounts = <Map<String, String>>[
    {
      'role': 'Admin',
      'name': 'Demo Admin',
      'username': 'demo_admin',
      'phone': '9111100001',
    },
    {
      'role': 'Customer',
      'name': 'Demo Customer',
      'username': 'demo_customer',
      'phone': '9111100002',
    },
    {
      'role': 'Provider',
      'name': 'Demo Pro',
      'username': 'demo_provider',
      'phone': '9111100003',
    },
  ];

  /// Tables included in JSON backups (order also used for safe restores).
  static const backupTables = <String>[
    'users',
    'customers',
    'addresses',
    'service_categories',
    'services',
    'bookings_v2',
    'booking_status_history',
    'booking_assignments',
    'demo_payments',
    'demo_refunds',
    'reviews_v2',
    'support_tickets',
    'support_messages',
    'chat_conversations',
    'chat_messages',
    'coupons_v2',
    'coupon_usage_v2',
    'notifications_v2',
    'notification_preferences',
    'provider_profiles',
    'provider_skills',
    'provider_documents',
    'provider_service_areas',
    'provider_availability',
    'provider_earnings',
    'payout_requests',
    'payout_items',
    'booking_quotes',
    'booking_quote_items',
    'recurring_plans',
    'recurring_visits',
    'disputes',
    'dispute_messages',
    'sos_reports',
    'audit_logs_v2',
    'memberships',
    'amc_plans',
    'amc_subscriptions',
    'referrals',
    'loyalty_points',
    'favorites_v2',
    'recently_viewed',
    'app_settings_v2',
  ];

  static const _backupMetaKeys = <String>{
    'exported_at',
    'export_version',
    'app',
    'format',
    'version',
    'counts',
  };

  static const _tableRequiredColumns = <String, List<String>>{
    'users': [
      'id',
      'full_name',
      'phone',
      'password_hash',
      'role',
      'created_at'
    ],
    'bookings_v2': [
      'id',
      'booking_number',
      'service_name',
      'category_name',
      'price',
      'total_amount',
      'address_text',
      'scheduled_date',
      'scheduled_slot',
      'status',
      'created_at',
    ],
    'services': ['id', 'category_name', 'name', 'description', 'price'],
    'service_categories': ['id', 'name'],
    'provider_profiles': ['user_id', 'display_name', 'phone'],
  };

  /// Validates a decoded backup object without touching the database.
  /// Returns {ok, errors, tables, version, exportedAt}.
  Map<String, Object?> validateBackup(dynamic backup) {
    final errors = <String>[];
    final counts = <String, int>{};
    if (backup is! Map) {
      return {
        'ok': false,
        'errors': ['Backup must be a JSON object.'],
        'tables': counts,
        'version': null,
        'exportedAt': null,
      };
    }
    final known = backupTables.toSet();
    String? version;
    String? exportedAt;
    var tableKeys = 0;
    for (final entry in backup.entries) {
      final key = '${entry.key}';
      final value = entry.value;
      if (key == 'export_version') {
        version = '$value';
        continue;
      }
      if (key == 'exported_at') {
        exportedAt = '$value';
        continue;
      }
      if (_backupMetaKeys.contains(key)) continue;
      if (value is! List) {
        errors.add('Field "$key" must be a list of rows.');
        continue;
      }
      tableKeys++;
      if (!known.contains(key)) {
        errors.add('Unknown table "$key" in backup.');
        continue;
      }
      if (value.length > 50000) {
        errors.add('Table "$key" has too many rows (${value.length}).');
        continue;
      }
      counts[key] = value.length;
      final required = _tableRequiredColumns[key];
      final seenPhones = <String>{};
      final seenUsernames = <String>{};
      for (var i = 0; i < value.length; i++) {
        final row = value[i];
        if (row is! Map) {
          errors.add('$key row ${i + 1} is not an object.');
          continue;
        }
        for (final cell in row.entries) {
          final v = cell.value;
          if (v is Map || v is List) {
            errors.add('$key row ${i + 1} has a nested value in "${cell.key}".');
            break;
          }
        }
        if (required != null) {
          for (final col in required) {
            if (!row.containsKey(col) || row[col] == null) {
              errors.add('$key row ${i + 1} is missing required column "$col".');
              break;
            }
          }
        }
        if (key == 'users') {
          final role = '${row['role']}';
          if (!['admin', 'customer', 'provider'].contains(role)) {
            errors.add('User row ${i + 1} has an invalid role "$role".');
          }
          final phone = '${row['phone'] ?? ''}';
          if (phone.isEmpty || !seenPhones.add(phone)) {
            errors.add('User row ${i + 1} has a missing or duplicate phone.');
          }
          final username = row['username'];
          if (username != null && '$username'.isNotEmpty) {
            if (!seenUsernames.add('$username')) {
              errors.add('User row ${i + 1} has a duplicate username "$username".');
            }
          }
        }
        if (key == 'bookings_v2') {
          final status = '${row['status']}';
          if (![
            'REQUESTED',
            'ASSIGNED',
            'ACCEPTED',
            'ARRIVED',
            'IN_PROGRESS',
            'COMPLETED',
            'CANCELLED',
            'REJECTED',
          ].contains(status)) {
            errors.add('Booking row ${i + 1} has an invalid status "$status".');
          }
        }
        if (errors.length > 30) break;
      }
      if (errors.length > 30) break;
    }
    if (tableKeys == 0) {
      errors.add('Backup does not contain any Servia tables.');
    } else {
      final users = backup['users'];
      if (users is! List || users.isEmpty) {
        errors.add('Backup must contain at least one user.');
      } else if (!users.any((u) => u is Map && '${u['role']}' == 'admin')) {
        errors.add('Backup must contain at least one administrator account.');
      }
    }
    return {
      'ok': errors.isEmpty,
      'errors': errors,
      'tables': counts,
      'version': version,
      'exportedAt': exportedAt,
    };
  }

  /// Restores a JSON backup exported by [exportData]. When [wipe] is true all
  /// known tables are cleared first. The current administrator must still have
  /// an admin account after the restore so nobody gets locked out.
  Future<String?> importBackup(String jsonText,
      {required int adminUserId, bool wipe = false}) async {
    final db = await database;
    if (!await _isAdmin(db, adminUserId)) {
      return 'Only an administrator can restore backups.';
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(jsonText);
    } catch (e) {
      return 'Backup is not valid JSON: $e';
    }
    final report = validateBackup(decoded);
    if (report['ok'] != true) {
      final errors = (report['errors'] as List).take(3).join(' ');
      return 'Backup validation failed: $errors';
    }
    final map = (decoded as Map).map((k, v) => MapEntry('$k', v));
    try {
      await db.transaction((txn) async {
        if (wipe) {
          for (final t in backupTables.reversed) {
            await txn.delete(t);
          }
        }
        for (final table in backupTables) {
          final rows = map[table];
          if (rows is! List || rows.isEmpty) continue;
          final info = await txn.rawQuery('PRAGMA table_info($table)');
          final cols = info.map((c) => '${c['name']}').toSet();
          for (final raw in rows) {
            final row = <String, Object?>{};
            (raw as Map).forEach((k, v) {
              final key = '$k';
              if (cols.contains(key)) row[key] = v;
            });
            if (row.isEmpty) continue;
            await txn.insert(table, row,
                conflictAlgorithm: ConflictAlgorithm.replace);
          }
        }
        // Safety: the restoring admin must still exist as an active admin.
        final stillAdmin = await txn.query('users',
            where: "id = ? AND role = 'admin' AND is_active = 1",
            whereArgs: [adminUserId],
            limit: 1);
        if (stillAdmin.isEmpty) {
          throw StateError(
              'The backup does not include your administrator account. Restore was cancelled to avoid locking you out.');
        }
      });
    } catch (e) {
      final msg = '$e';
      if (msg.contains('The backup does not include your administrator')) {
        return 'The backup does not include your administrator account. Restore was cancelled to avoid locking you out.';
      }
      return 'Restore failed: $msg';
    }
    await _audit(
        adminUserId,
        'admin',
        'backup_restored',
        'workspace',
        null,
        '${wipe ? 'Wipe + restore' : 'Merge restore'} • ${(report['tables'] as Map).entries.where((e) => (e.value as int) > 0).map((e) => '${e.key}:${e.value}').join(', ')}');
    await _notify(
        userId: adminUserId,
        role: 'admin',
        title: 'Backup restored',
        body:
            'Workspace restored from backup${wipe ? ' (existing data replaced)' : ' (merged)'}.',
        type: 'account');
    return null;
  }

  Future<int?> _ensureDemoAccount(
      {required String name,
      required String phone,
      required String username,
      required String email,
      required String role,
      int? actingAdminId}) async {
    final db = await database;
    final ex = await db.query('users',
        where: 'username = ? OR phone = ?', whereArgs: [username, phone], limit: 1);
    if (ex.isNotEmpty) return _i(ex.first['id']);
    final err = role == 'admin' && actingAdminId != null
        ? await adminCreateUser(
            adminUserId: actingAdminId,
            fullName: name,
            phone: phone,
            email: email,
            password: demoPassword,
            role: role,
            username: username,
          )
        : await createAccount(
            fullName: name,
            phone: phone,
            email: email,
            password: demoPassword,
            role: role,
            username: username,
          );
    if (err != null) throw StateError(err);
    final rows = await db.query('users',
        where: 'username = ?', whereArgs: [username], limit: 1);
    return rows.isEmpty ? null : _i(rows.first['id']);
  }

  /// Seeds a complete, realistic demo workspace (demo admin/customer/providers,
  /// bookings, payment, quote, recurring plan, AMC subscription and a dispute).
  /// Existing demo accounts are reused. Returns an error message or null.
  Future<String?> seedDemoWorkspace({int? adminUserId}) async {
    final db = await database;
    try {
      final validAdminId =
          adminUserId != null && await _isAdmin(db, adminUserId)
              ? adminUserId
              : null;
      final demoAdminId = await _ensureDemoAccount(
          name: 'Demo Admin',
          phone: '9111100001',
          username: 'demo_admin',
          email: 'demo.admin@servia.local',
          role: 'admin',
          actingAdminId: validAdminId);
      final customerId = await _ensureDemoAccount(
          name: 'Demo Customer',
          phone: '9111100002',
          username: 'demo_customer',
          email: 'demo.customer@servia.local',
          role: 'customer');
      final providerId = await _ensureDemoAccount(
          name: 'Demo Pro',
          phone: '9111100003',
          username: 'demo_provider',
          email: 'demo.pro@servia.local',
          role: 'provider');
      final provider2Id = await _ensureDemoAccount(
          name: 'Demo Expert',
          phone: '9111100004',
          username: 'demo_provider2',
          email: 'demo.expert@servia.local',
          role: 'provider');
      if (demoAdminId == null || customerId == null || providerId == null) {
        return 'Could not create the demo accounts.';
      }
      var actingAdmin = adminUserId != null && await _isAdmin(db, adminUserId)
          ? adminUserId
          : demoAdminId;
      if (!await _isAdmin(db, actingAdmin)) actingAdmin = demoAdminId;
      await _audit(actingAdmin, 'admin', 'demo_seed', 'workspace', null,
          'Demo workspace seed');
      // Provider profiles: approved + online + skills + service area.
      for (final pid in [providerId, if (provider2Id != null) provider2Id]) {
        final prof = await db.query('provider_profiles',
            where: 'user_id = ?', whereArgs: [pid], limit: 1);
        if (prof.isEmpty ||
            '${prof.first['verification_status']}' != 'APPROVED') {
          await setProviderVerification(
              userId: pid,
              status: 'APPROVED',
              note: 'Demo workspace approval',
              adminUserId: actingAdmin);
        }
        await setProviderOnline(pid, true);
      }
      final skills1 = await db.query('provider_skills',
          where: 'provider_user_id = ?', whereArgs: [providerId], limit: 1);
      if (skills1.isEmpty) {
        await addProviderSkill(
            userId: providerId,
            category: 'AC & Appliances',
            serviceName: 'AC Deep Cleaning & Service');
        await addProviderSkill(
            userId: providerId,
            category: 'Cleaning & Pest',
            serviceName: 'Sofa & Carpet Deep Cleaning');
        await addProviderArea(userId: providerId, area: 'Gurgaon');
      }
      if (provider2Id != null) {
        final skills2 = await db.query('provider_skills',
            where: 'provider_user_id = ?', whereArgs: [provider2Id], limit: 1);
        if (skills2.isEmpty) {
          await addProviderSkill(
              userId: provider2Id,
              category: 'AC & Appliances',
              serviceName: 'AC Deep Cleaning & Service');
          await addProviderArea(userId: provider2Id, area: 'Gurgaon');
        }
      }
      final existingBookings = await db.query('bookings_v2',
          where: 'customer_user_id = ?', whereArgs: [customerId], limit: 1);
      if (existingBookings.isEmpty) {
        final now = DateTime.now();
        final address = '12 Demo Street, Sector 45, Gurgaon';
        Map<String, double> totals(double price) => {
              'tax': double.parse((price * 0.18).toStringAsFixed(2)),
              'total': double.parse((price * 1.18).toStringAsFixed(2)),
            };
        // 1. Completed AC service (paid online) -> earnings + review-ready.
        final acTotals = totals(599);
        final completedId = await createBookingV2(
          customerUserId: customerId,
          customerName: 'Demo Customer',
          customerPhone: '9111100002',
          serviceId: 'svc-ac',
          serviceName: 'AC Deep Cleaning & Service',
          categoryName: 'AC & Appliances',
          price: 599,
          discountAmount: 0,
          taxAmount: acTotals['tax']!,
          totalAmount: acTotals['total']!,
          addressText: address,
          scheduledDate: _dateOnly(now.subtract(const Duration(days: 3))),
          scheduledSlot: '09:00 AM - 10:00 AM',
          paymentMethod: 'UPI Demo',
        );
        for (final status in [
          'ACCEPTED',
          'ARRIVED',
          'IN_PROGRESS',
          'COMPLETED'
        ]) {
          await updateBookingStatusV2(
              bookingId: completedId,
              status: status,
              note: 'Demo workspace lifecycle',
              actorRole: 'provider',
              actorUserId: providerId);
        }
        final payId = newId();
        await saveDemoPayment(
            id: payId,
            bookingId: completedId,
            amount: acTotals['total']!,
            method: 'UPI Demo',
            succeeded: true);
        // 2. Upcoming sofa cleaning (assigned, unpaid).
        final sofaTotals = totals(899);
        final sofaId = await createBookingV2(
          customerUserId: customerId,
          customerName: 'Demo Customer',
          customerPhone: '9111100002',
          serviceId: 'svc-sofa',
          serviceName: 'Sofa & Carpet Deep Cleaning',
          categoryName: 'Cleaning & Pest',
          price: 899,
          discountAmount: 0,
          taxAmount: sofaTotals['tax']!,
          totalAmount: sofaTotals['total']!,
          addressText: address,
          scheduledDate: _dateOnly(now.add(const Duration(days: 1))),
          scheduledSlot: '11:00 AM - 12:30 PM',
          paymentMethod: 'Cash on Service',
        );
        // 3. Another upcoming AC booking for the second provider.
        final ac2Totals = totals(599);
        final ac2Id = await createBookingV2(
          customerUserId: customerId,
          customerName: 'Demo Customer',
          customerPhone: '9111100002',
          serviceId: 'svc-ac',
          serviceName: 'AC Deep Cleaning & Service',
          categoryName: 'AC & Appliances',
          price: 599,
          discountAmount: 0,
          taxAmount: ac2Totals['tax']!,
          totalAmount: ac2Totals['total']!,
          addressText: address,
          scheduledDate: _dateOnly(now.add(const Duration(days: 2))),
          scheduledSlot: '02:00 PM - 03:00 PM',
          paymentMethod: 'UPI Demo',
        );
        // Quote on the sofa booking.
        await submitBookingQuote(
          bookingId: sofaId,
          providerUserId: providerId,
          title: 'Fabric protector add-on',
          note: 'Recommended for light-coloured sofa fabric. Takes 15 extra minutes.',
          items: [
            {'description': 'Fabric protector coating', 'quantity': 1, 'unit_price': 349},
          ],
        );
        // Recurring monthly plan, due today so "Run due visits" works instantly.
        await createRecurringPlan(
          customerUserId: customerId,
          serviceId: 'svc-ac',
          serviceName: 'AC Deep Cleaning & Service',
          categoryName: 'AC & Appliances',
          price: 599,
          addressText: address,
          frequency: 'MONTHLY',
          scheduledSlot: '10:00 AM - 11:00 AM',
          paymentMethod: 'UPI Demo',
          instructions: 'Demo workspace recurring visit',
          startDate: _dateOnly(now),
        );
        // Active AMC subscription so AMC tools are populated.
        final plans = await getAmcPlans();
        if (plans.isNotEmpty) {
          final p = plans.first;
          await subscribeAmc(
              userId: customerId,
              planId: '${p['id']}',
              planName: '${p['name']}');
        }
        // Open dispute on the completed booking (has an online payment).
        await raiseDispute(
          bookingId: completedId,
          customerUserId: customerId,
          category: 'Service quality',
          title: 'Cooling issue after AC service',
          description:
              'The AC started making noise and cooling dropped within a day of the deep cleaning visit. Requesting a re-check or refund.',
        );
        // Support ticket for the admin queue.
        await createSupportTicket(
          id: newId(),
          userId: customerId,
          bookingId: ac2Id,
          subject: 'Reschedule query for upcoming AC visit',
          category: 'Booking',
          description: 'Would like to move the upcoming AC visit to the evening slot.',
        );
      }
      return null;
    } catch (e) {
      return 'Demo seed failed: $e';
    }
  }

  /// Wipes workspace data, keeps the current administrator, re-seeds the
  /// catalogue and loads the demo workspace again.
  Future<String?> resetDemoWorkspace({required int adminUserId}) async {
    final db = await database;
    if (!await _isAdmin(db, adminUserId)) {
      return 'Only an administrator can reset the workspace.';
    }
    final adminRows = await db.query('users',
        where: 'id = ?', whereArgs: [adminUserId], limit: 1);
    if (adminRows.isEmpty) return 'Administrator account not found.';
    final adminRow = Map<String, Object?>.from(adminRows.first);
    try {
      await db.transaction((txn) async {
        for (final t in backupTables.reversed) {
          await txn.delete(t);
        }
        await txn.delete('sessions');
        await txn.delete('login_history');
        await txn.insert('users', adminRow);
      });
      await _seed(db);
      final err = await seedDemoWorkspace(adminUserId: adminUserId);
      if (err != null) return err;
      await _audit(adminUserId, 'admin', 'demo_reset', 'workspace', null,
          'Workspace reset with fresh demo data');
      await _notify(
          userId: adminUserId,
          role: 'admin',
          title: 'Demo workspace reset',
          body:
              'All workspace data was reset and reloaded with the demo workspace.',
          type: 'account');
      return null;
    } catch (e) {
      return 'Reset failed: $e';
    }
  }

  // =====================================================================
  // OPS SCORECARDS, SLA QUEUE & CSV EXPORTS
  // =====================================================================

  Future<Map<String, Object?>> getOpsScorecards() async {
    final db = await database;
    Future<int> c(String sql, [List<Object?> args = const []]) async =>
        Sqflite.firstIntValue(await db.rawQuery(sql, args)) ?? 0;
    Future<double> s(String sql, [List<Object?> args = const []]) async =>
        _d((await db.rawQuery(sql, args)).first.values.first);
    final total = await c('SELECT COUNT(*) FROM bookings_v2');
    final completed =
        await c("SELECT COUNT(*) FROM bookings_v2 WHERE status = 'COMPLETED'");
    final cancelled =
        await c("SELECT COUNT(*) FROM bookings_v2 WHERE status IN ('CANCELLED','REJECTED')");
    final active = await c(
        "SELECT COUNT(*) FROM bookings_v2 WHERE status IN ('REQUESTED','ASSIGNED','ACCEPTED','ARRIVED','IN_PROGRESS')");
    final unassigned =
        await c("SELECT COUNT(*) FROM bookings_v2 WHERE status = 'REQUESTED'");
    final revenue = await s(
        "SELECT COALESCE(SUM(amount),0) FROM demo_payments WHERE status = 'SUCCESS' AND booking_id IS NOT NULL AND booking_id NOT LIKE 'wallet:%'");
    final activeCustomers = await c(
        'SELECT COUNT(DISTINCT customer_user_id) FROM bookings_v2 WHERE customer_user_id IS NOT NULL');
    final repeatCustomers = await c(
        'SELECT COUNT(*) FROM (SELECT customer_user_id FROM bookings_v2 WHERE customer_user_id IS NOT NULL GROUP BY customer_user_id HAVING COUNT(*) > 1)');
    final openDisputes = await c(
        "SELECT COUNT(*) FROM disputes WHERE status IN ('OPEN','UNDER_REVIEW')");
    final totalDisputes = await c('SELECT COUNT(*) FROM disputes');
    final resolvedDisputes = await c(
        "SELECT COUNT(*) FROM disputes WHERE status IN ('RESOLVED','REJECTED')");
    final pendingQuotes = await c(
        "SELECT COUNT(*) FROM booking_quotes WHERE status = 'PENDING'");
    final pendingPayouts = await c(
        "SELECT COUNT(*) FROM payout_requests WHERE status IN ('PENDING','APPROVED')");
    final pendingPayoutAmount = await s(
        "SELECT COALESCE(SUM(amount),0) FROM payout_requests WHERE status IN ('PENDING','APPROVED')");
    final paidPayouts = await s(
        "SELECT COALESCE(SUM(amount),0) FROM payout_requests WHERE status = 'PAID'");
    final pendingRefunds = await c(
        "SELECT COUNT(*) FROM demo_refunds WHERE status = 'PENDING'");
    final openTickets =
        await c("SELECT COUNT(*) FROM support_tickets WHERE status != 'CLOSED'");
    final pendingKyc = await c(
        "SELECT COUNT(*) FROM provider_profiles WHERE verification_status = 'PENDING'");
    final activeRecurring =
        await c("SELECT COUNT(*) FROM recurring_plans WHERE status = 'ACTIVE'");
    final activeAmc = await c(
        "SELECT COUNT(*) FROM amc_subscriptions WHERE status = 'ACTIVE'");
    final approvedProviders = await c(
        "SELECT COUNT(*) FROM provider_profiles WHERE verification_status = 'APPROVED'");
    final timedOut = await c(
        "SELECT COUNT(*) FROM booking_assignments WHERE assignment_status = 'TIMED_OUT'");
    // Unpaid provider balance (earned but not yet paid out).
    final payoutLiability = await s('''
      SELECT COALESCE(SUM(CASE WHEN status = 'EARNED' THEN net_amount ELSE 0 END), 0)
      FROM provider_earnings
    ''');
    final avgBookingValue =
        total == 0 ? 0.0 : double.parse((revenue / total).toStringAsFixed(2));
    final completionRate =
        total == 0 ? 0.0 : double.parse((completed * 100 / total).toStringAsFixed(1));
    final cancelRate =
        total == 0 ? 0.0 : double.parse((cancelled * 100 / total).toStringAsFixed(1));
    final repeatRate = activeCustomers == 0
        ? 0.0
        : double.parse((repeatCustomers * 100 / activeCustomers).toStringAsFixed(1));
    return {
      'generatedAt': _now(),
      'totalBookings': total,
      'activeBookings': active,
      'completedBookings': completed,
      'cancelledBookings': cancelled,
      'unassignedBookings': unassigned,
      'completionRate': completionRate,
      'cancelRate': cancelRate,
      'revenue': double.parse(revenue.toStringAsFixed(2)),
      'avgBookingValue': avgBookingValue,
      'customers': activeCustomers,
      'repeatCustomers': repeatCustomers,
      'repeatRate': repeatRate,
      'openDisputes': openDisputes,
      'totalDisputes': totalDisputes,
      'resolvedDisputes': resolvedDisputes,
      'disputeRate': total == 0
          ? 0.0
          : double.parse((totalDisputes * 100 / total).toStringAsFixed(1)),
      'pendingQuotes': pendingQuotes,
      'pendingPayouts': pendingPayouts,
      'pendingPayoutAmount': double.parse(pendingPayoutAmount.toStringAsFixed(2)),
      'paidPayouts': double.parse(paidPayouts.toStringAsFixed(2)),
      'payoutLiability': double.parse(payoutLiability.toStringAsFixed(2)),
      'pendingRefunds': pendingRefunds,
      'openTickets': openTickets,
      'pendingKyc': pendingKyc,
      'activeRecurring': activeRecurring,
      'activeAmc': activeAmc,
      'approvedProviders': approvedProviders,
      'timedOutAssignments': timedOut,
    };
  }

  Future<List<Map<String, Object?>>> getProviderScorecards() async {
    final db = await database;
    final providers = await db.rawQuery('''
      SELECT u.id, u.full_name, u.phone, u.username, u.is_active, u.is_blocked,
        COALESCE(p.verification_status, 'PENDING') AS verification_status,
        COALESCE(p.is_available, 0) AS is_available,
        COALESCE(p.rating, 0) AS rating,
        (SELECT COUNT(*) FROM bookings_v2 b WHERE b.provider_user_id = u.id AND b.status = 'COMPLETED') AS completed_jobs,
        (SELECT COUNT(*) FROM bookings_v2 b WHERE b.provider_user_id = u.id AND b.status IN ('ASSIGNED','ACCEPTED','ARRIVED','IN_PROGRESS')) AS active_jobs,
        (SELECT COUNT(*) FROM bookings_v2 b WHERE b.provider_user_id = u.id AND b.status IN ('CANCELLED','REJECTED')) AS cancelled_jobs,
        (SELECT COUNT(*) FROM booking_assignments a WHERE a.provider_user_id = u.id AND a.assignment_status = 'TIMED_OUT') AS timed_out,
        (SELECT COUNT(*) FROM disputes d WHERE d.provider_user_id = u.id) AS disputes,
        (SELECT COALESCE(SUM(e.net_amount), 0) FROM provider_earnings e WHERE e.provider_user_id = u.id AND e.status IN ('EARNED','PAID')) AS net_earnings,
        (SELECT COALESCE(SUM(pr.amount), 0) FROM payout_requests pr WHERE pr.provider_user_id = u.id AND pr.status = 'PAID') AS paid_out,
        (SELECT COALESCE(AVG(r.rating), 0) FROM reviews_v2 r WHERE r.provider_user_id = u.id) AS avg_review_rating,
        (SELECT COUNT(*) FROM reviews_v2 r WHERE r.provider_user_id = u.id) AS review_count
      FROM users u LEFT JOIN provider_profiles p ON p.user_id = u.id
      WHERE u.role = 'provider'
      ORDER BY completed_jobs DESC, rating DESC, u.id ASC
    ''');
    final out = <Map<String, Object?>>[];
    for (final p in providers) {
      final m = Map<String, Object?>.from(p);
      m['available_payout'] =
          await _availablePayoutBalance(db, _i(p['id']));
      out.add(m);
    }
    return out;
  }

  /// Unified SLA queue of items waiting on someone. Each item carries an age,
  /// priority (HIGH/MEDIUM/LOW) and target SLA in hours.
  Future<List<Map<String, Object?>>> getSlaQueue() async {
    final db = await database;
    final now = DateTime.now();
    final items = <Map<String, Object?>>[];
    void add({
      required String type,
      required String entityId,
      required String reference,
      required String title,
      required String subtitle,
      required String status,
      required String? createdAt,
      required String priority,
      required double slaHours,
      String? bookingId,
    }) {
      final t = DateTime.tryParse(createdAt ?? '');
      final ageMinutes = t == null ? 0 : now.difference(t).inMinutes;
      final age = ageMinutes < 0 ? 0 : ageMinutes;
      final breached = age > slaHours * 60;
      items.add({
        'type': type,
        'entity_id': entityId,
        'booking_id': bookingId,
        'reference': reference,
        'title': title,
        'subtitle': subtitle,
        'status': status,
        'created_at': createdAt,
        'age_minutes': age,
        'age_hours': double.parse((age / 60).toStringAsFixed(1)),
        'priority': priority,
        'sla_hours': slaHours,
        'breached': breached,
      });
    }

    final unassigned = await db.rawQuery(
        "SELECT id, booking_number, service_name, customer_name, scheduled_date, scheduled_slot, created_at FROM bookings_v2 WHERE status = 'REQUESTED' ORDER BY created_at ASC");
    for (final b in unassigned) {
      final t = DateTime.tryParse('${b['created_at']}');
      final mins = t == null ? 0 : now.difference(t).inMinutes;
      add(
        type: 'Unassigned booking',
        entityId: '${b['id']}',
        bookingId: '${b['id']}',
        reference: '${b['booking_number'] ?? b['id']}',
        title: '${b['service_name']} needs a provider',
        subtitle:
            '${b['customer_name'] ?? 'Customer'} • ${b['scheduled_date']} ${b['scheduled_slot']}',
        status: 'REQUESTED',
        createdAt: '${b['created_at']}',
        priority: mins >= 30 ? 'HIGH' : 'MEDIUM',
        slaHours: 2,
      );
    }
    final stalled = await db.rawQuery('''
      SELECT b.id, b.booking_number, b.service_name, b.provider_name, b.created_at,
        a.accept_deadline
      FROM bookings_v2 b
      JOIN booking_assignments a ON a.booking_id = b.id
        AND a.assignment_status = 'ASSIGNED' AND a.provider_user_id = b.provider_user_id
      WHERE b.status = 'ASSIGNED' AND a.accept_deadline IS NOT NULL AND a.accept_deadline < ?
      GROUP BY b.id
    ''', [_now()]);
    for (final b in stalled) {
      add(
        type: 'Dispatch timeout',
        entityId: '${b['id']}',
        bookingId: '${b['id']}',
        reference: '${b['booking_number'] ?? b['id']}',
        title: '${b['service_name']} — acceptance overdue',
        subtitle: '${b['provider_name'] ?? 'Provider'} has not accepted yet',
        status: 'ASSIGNED',
        createdAt: '${b['created_at']}',
        priority: 'HIGH',
        slaHours: 0.5,
      );
    }
    final quotes = await db.rawQuery('''
      SELECT q.id, q.title, q.total_amount, q.created_at, b.booking_number, b.service_name,
        b.customer_name
      FROM booking_quotes q JOIN bookings_v2 b ON b.id = q.booking_id
      WHERE q.status = 'PENDING'
    ''');
    for (final q in quotes) {
      add(
        type: 'Quote approval',
        entityId: '${q['id']}',
        bookingId: null,
        reference: '${q['booking_number'] ?? q['id']}',
        title: '${q['title']} — ₹${_d(q['total_amount']).toStringAsFixed(2)}',
        subtitle:
            '${q['customer_name'] ?? 'Customer'} to approve for ${q['service_name']}',
        status: 'PENDING',
        createdAt: '${q['created_at']}',
        priority: 'LOW',
        slaHours: 24,
      );
    }
    final disputes = await db.rawQuery('''
      SELECT d.id, d.title, d.status, d.created_at, d.category, b.booking_number,
        u.full_name AS customer_name
      FROM disputes d LEFT JOIN bookings_v2 b ON b.id = d.booking_id
      LEFT JOIN users u ON u.id = d.customer_user_id
      WHERE d.status IN ('OPEN','UNDER_REVIEW')
    ''');
    for (final d in disputes) {
      final t = DateTime.tryParse('${d['created_at']}');
      final hours = t == null ? 0 : now.difference(t).inHours;
      add(
        type: 'Dispute review',
        entityId: '${d['id']}',
        reference: '${d['booking_number'] ?? d['id']}',
        title: '${d['title']} (${d['category']})',
        subtitle: '${d['customer_name'] ?? 'Customer'} • ${'${d['status']}'.replaceAll('_', ' ').toLowerCase()}',
        status: '${d['status']}',
        createdAt: '${d['created_at']}',
        priority: hours >= 24 ? 'HIGH' : 'MEDIUM',
        slaHours: 24,
      );
    }
    final payouts = await db.rawQuery('''
      SELECT p.id, p.amount, p.status, p.requested_at,
        COALESCE(u.full_name, 'Provider') AS provider_name
      FROM payout_requests p LEFT JOIN users u ON u.id = p.provider_user_id
      WHERE p.status IN ('PENDING','APPROVED')
    ''');
    for (final p in payouts) {
      final t = DateTime.tryParse('${p['requested_at']}');
      final hours = t == null ? 0 : now.difference(t).inHours;
      add(
        type: 'Payout processing',
        entityId: '${p['id']}',
        reference: '₹${_d(p['amount']).toStringAsFixed(2)}',
        title: 'Payout ${'${p['status']}'.toLowerCase()} — ${p['provider_name']}',
        subtitle: '₹${_d(p['amount']).toStringAsFixed(2)} payout request',
        status: '${p['status']}',
        createdAt: '${p['requested_at']}',
        priority: hours >= 24 ? 'MEDIUM' : 'LOW',
        slaHours: 48,
      );
    }
    final refunds = await db.rawQuery('''
      SELECT r.id, r.amount, r.reason, r.created_at, p.reference
      FROM demo_refunds r LEFT JOIN demo_payments p ON p.id = r.payment_id
      WHERE r.status = 'PENDING'
    ''');
    for (final r in refunds) {
      add(
        type: 'Refund approval',
        entityId: '${r['id']}',
        reference: '${r['reference'] ?? r['id']}',
        title: 'Refund ₹${_d(r['amount']).toStringAsFixed(2)} — ${r['reason']}',
        subtitle: 'Pending since ${r['created_at']}',
        status: 'PENDING',
        createdAt: '${r['created_at']}',
        priority: 'MEDIUM',
        slaHours: 24,
      );
    }
    final tickets = await db.rawQuery('''
      SELECT t.id, t.subject, t.category, t.status, t.created_at, t.user_id,
        u.full_name
      FROM support_tickets t LEFT JOIN users u ON u.id = t.user_id
      WHERE t.status != 'CLOSED'
    ''');
    for (final t in tickets) {
      add(
        type: 'Support ticket',
        entityId: '${t['id']}',
        reference: '${t['category']}',
        title: '${t['subject']}',
        subtitle: '${t['full_name'] ?? 'Guest'} • ${t['status']}',
        status: '${t['status']}',
        createdAt: '${t['created_at']}',
        priority: 'MEDIUM',
        slaHours: 24,
      );
    }
    final kyc = await db.rawQuery('''
      SELECT p.user_id, p.display_name, p.created_at, u.full_name
      FROM provider_profiles p JOIN users u ON u.id = p.user_id
      WHERE p.verification_status = 'PENDING'
    ''');
    for (final k in kyc) {
      add(
        type: 'Provider KYC',
        entityId: '${k['user_id']}',
        reference: 'KYC',
        title: '${k['full_name'] ?? k['display_name']} awaits verification',
        subtitle: 'Review documents to activate the provider',
        status: 'PENDING',
        createdAt: '${k['created_at']}',
        priority: 'MEDIUM',
        slaHours: 24,
      );
    }
    const rank = {'HIGH': 0, 'MEDIUM': 1, 'LOW': 2};
    items.sort((a, b) {
      final p = (rank[a['priority']] ?? 3).compareTo(rank[b['priority']] ?? 3);
      if (p != 0) return p;
      return _i(b['age_minutes']).compareTo(_i(a['age_minutes']));
    });
    return items;
  }

  // ---------- CSV EXPORTS ----------

  Future<String> csvBookings() async {
    final rows = await (await database).rawQuery('''
      SELECT b.booking_number, b.customer_name, b.customer_phone, b.service_name,
        b.category_name, b.provider_name, b.status, b.payment_status, b.payment_method,
        b.price, b.discount_amount, b.tax_amount, b.total_amount, b.scheduled_date,
        b.scheduled_slot, b.created_at
      FROM bookings_v2 b ORDER BY b.created_at DESC
    ''');
    return _csvRows(
      [
        'Booking Number',
        'Customer',
        'Phone',
        'Service',
        'Category',
        'Provider',
        'Status',
        'Payment Status',
        'Payment Method',
        'Price',
        'Discount',
        'Tax',
        'Total',
        'Scheduled Date',
        'Slot',
        'Created At',
      ],
      rows
          .map((r) => [
                r['booking_number'],
                r['customer_name'],
                r['customer_phone'],
                r['service_name'],
                r['category_name'],
                r['provider_name'],
                r['status'],
                r['payment_status'],
                r['payment_method'],
                r['price'],
                r['discount_amount'],
                r['tax_amount'],
                r['total_amount'],
                r['scheduled_date'],
                r['scheduled_slot'],
                r['created_at'],
              ])
          .toList(),
    );
  }

  Future<String> csvDisputes() async {
    final rows = await getDisputes();
    return _csvRows(
      [
        'Dispute ID',
        'Booking Number',
        'Customer',
        'Provider',
        'Category',
        'Title',
        'Status',
        'Resolution Type',
        'Resolution Amount',
        'Created At',
        'Resolved At',
      ],
      rows
          .map((r) => [
                r['id'],
                r['booking_number'],
                r['customer_name'],
                r['provider_name'],
                r['category'],
                r['title'],
                r['status'],
                r['resolution_type'],
                r['resolution_amount'],
                r['created_at'],
                r['resolved_at'],
              ])
          .toList(),
    );
  }

  Future<String> csvPayouts() async {
    final rows = await getPayoutRequests();
    return _csvRows(
      [
        'Payout ID',
        'Provider',
        'Phone',
        'Amount',
        'Status',
        'Reference',
        'Note',
        'Requested At',
        'Reviewed At',
        'Paid At',
      ],
      rows
          .map((r) => [
                r['id'],
                r['provider_name'],
                r['provider_phone'],
                r['amount'],
                r['status'],
                r['payout_ref'],
                r['note'],
                r['requested_at'],
                r['reviewed_at'],
                r['paid_at'],
              ])
          .toList(),
    );
  }

  Future<String> csvProviderScorecards() async {
    final rows = await getProviderScorecards();
    return _csvRows(
      [
        'Provider ID',
        'Name',
        'Phone',
        'Verification',
        'Online',
        'Rating',
        'Avg Review Rating',
        'Reviews',
        'Completed Jobs',
        'Active Jobs',
        'Cancelled Jobs',
        'Timed Out',
        'Disputes',
        'Net Earnings',
        'Paid Out',
        'Available Payout',
      ],
      rows
          .map((r) => [
                r['id'],
                r['full_name'],
                r['phone'],
                r['verification_status'],
                r['is_available'],
                r['rating'],
                r['avg_review_rating'],
                r['review_count'],
                r['completed_jobs'],
                r['active_jobs'],
                r['cancelled_jobs'],
                r['timed_out'],
                r['disputes'],
                r['net_earnings'],
                r['paid_out'],
                r['available_payout'],
              ])
          .toList(),
    );
  }

  Future<String> csvSlaQueue() async {
    final rows = await getSlaQueue();
    return _csvRows(
      [
        'Type',
        'Priority',
        'Reference',
        'Title',
        'Subtitle',
        'Status',
        'Age (minutes)',
        'SLA (hours)',
        'Breached',
      ],
      rows
          .map((r) => [
                r['type'],
                r['priority'],
                r['reference'],
                r['title'],
                r['subtitle'],
                r['status'],
                r['age_minutes'],
                r['sla_hours'],
                r['breached'] == true ? 'YES' : 'NO',
              ])
          .toList(),
    );
  }

  Future<String> csvOpsScorecards() async {
    final s = await getOpsScorecards();
    return _csvRows(
      ['Metric', 'Value'],
      s.entries.map((e) => [e.key, e.value]).toList(),
    );
  }

  Future<String> csvProviderStatement(int providerUserId) async {
    final st = await getProviderStatement(providerUserId);
    final earnings = (st['earnings'] as List).cast<Map<String, Object?>>();
    final payouts = (st['payouts'] as List).cast<Map<String, Object?>>();
    final b = StringBuffer()
      ..writeln('Servia Provider Statement')
      ..writeln('Generated,${_csvCell(_now())}')
      ..writeln('Gross Earnings,${st['gross']}')
      ..writeln('Commission,${st['commission']}')
      ..writeln('Net Earnings,${st['net']}')
      ..writeln('Available Balance,${st['available']}')
      ..writeln('Pending Payouts,${st['pending']}')
      ..writeln('Paid Out,${st['paid']}')
      ..writeln()
      ..writeln(
          'Earnings: Created At,Booking,Service,Gross,Commission,Net,Status')
      ..writeln();
    for (final e in earnings) {
      b.writeln([
        e['created_at'],
        e['booking_number'],
        e['service_name'],
        e['amount'],
        e['commission_amount'],
        e['net_amount'],
        e['status'],
      ].map(_csvCell).join(','));
    }
    b
      ..writeln()
      ..writeln('Payouts: Requested At,Amount,Status,Reference,Paid At,Note');
    for (final p in payouts) {
      b.writeln([
        p['requested_at'],
        p['amount'],
        p['status'],
        p['payout_ref'],
        p['paid_at'],
        p['admin_note'] ?? p['note'],
      ].map(_csvCell).join(','));
    }
    return b.toString();
  }
}
