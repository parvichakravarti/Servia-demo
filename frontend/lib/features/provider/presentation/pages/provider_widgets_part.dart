part of 'provider_portal.dart';

class _WeeklyEarningsBars extends StatelessWidget {
  final List<Map<String, Object?>> earnings;
  const _WeeklyEarningsBars({required this.earnings});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final today = DateTime.now();
    final days = List.generate(
      7,
      (i) => DateTime(today.year, today.month, today.day)
          .subtract(Duration(days: 6 - i)),
    );
    final totals = <String, double>{};
    for (final d in days) {
      totals[_key(d)] = 0;
    }
    for (final e in earnings) {
      final d = DateTime.tryParse('${e['created_at']}');
      if (d == null) continue;
      final k = _key(d);
      if (totals.containsKey(k)) {
        totals[k] = totals[k]! + ((e['net_amount'] as num?)?.toDouble() ?? 0);
      }
    }
    final maxVal = totals.values.fold<double>(0, (p, v) => v > p ? v : p);
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return SizedBox(
      height: 108,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final d in days)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if ((totals[_key(d)] ?? 0) > 0)
                      Text(
                        '₹${(totals[_key(d)]! / 1000).toStringAsFixed(1)}k',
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
                              (totals[_key(d)]! / maxVal) *
                                  (d == days.last ? 52 : 44),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: d == days.last
                              ? const [
                                  ServiaTheme.orangeSoft,
                                  ServiaTheme.orange,
                                ]
                              : [
                                  scheme.primary.withValues(alpha: 0.45),
                                  scheme.primary.withValues(alpha: 0.75),
                                ],
                        ),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(7),
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      d == days.last ? 'Today' : weekdays[d.weekday - 1],
                      style: TextStyle(
                        fontSize: 10,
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

  static String _key(DateTime d) => '${d.year}-${d.month}-${d.day}';
}

// ---------------------------------------------------------------------------
// Provider profile sheets
// ---------------------------------------------------------------------------

class _SkillsSheet extends ConsumerStatefulWidget {
  final List<Map<String, Object?>> skills;
  const _SkillsSheet({required this.skills});

  @override
  ConsumerState<_SkillsSheet> createState() => _SkillsSheetState();
}

class _SkillsSheetState extends ConsumerState<_SkillsSheet> {
  final _category = TextEditingController();
  final _service = TextEditingController();
  bool _saving = false;
  List<Map<String, Object?>> _items = [];

  @override
  void initState() {
    super.initState();
    _items = widget.skills;
  }

  @override
  void dispose() {
    _category.dispose();
    _service.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final uid = ref.read(sessionProvider).userId!;
    final list = await ref.read(dbProvider).getProviderSkills(uid);
    if (mounted) setState(() => _items = list);
  }

  Future<void> _add() async {
    final cat = _category.text.trim();
    final name = _service.text.trim();
    if (cat.length < 2 || name.length < 2) {
      showServiaSnack(
        context,
        'Enter a category and service name (at least 2 characters).',
        error: true,
      );
      return;
    }
    setState(() => _saving = true);
    final db = ref.read(dbProvider);
    final uid = ref.read(sessionProvider).userId!;
    final existing = await db.getProviderSkills(uid);
    final dup = existing.any(
      (s) =>
          '${s['category']}'.toLowerCase() == cat.toLowerCase() &&
          '${s['service_name']}'.toLowerCase() == name.toLowerCase(),
    );
    if (dup) {
      if (mounted) {
        setState(() => _saving = false);
        showServiaSnack(context, 'You already added this skill.', error: true);
      }
      return;
    }
    await db.addProviderSkill(userId: uid, category: cat, serviceName: name);
    _category.clear();
    _service.clear();
    if (mounted) {
      setState(() => _saving = false);
      showServiaSnack(context, 'Skill "$name" added.');
      await _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Skills & services you offer',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
          ),
          const SizedBox(height: 2),
          Text(
            'Matching skills improve your chance of being auto-assigned.',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _category,
                  decoration: const InputDecoration(
                      labelText: 'Category (e.g. AC & Appliances)'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _service,
                  decoration: const InputDecoration(
                      labelText: 'Service (e.g. AC Service)'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: _saving ? null : _add,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add skill'),
            ),
          ),
          const Divider(height: 20),
          Expanded(
            child: _items.isEmpty
                ? const EmptyState(
                    icon: Icons.handyman_outlined,
                    title: 'No skills yet',
                    subtitle: 'Add the categories and services you can handle.',
                  )
                : ListView.separated(
                    itemCount: _items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final s = _items[i];
                      return SoftCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.handyman_rounded,
                                color: ServiaTheme.orange, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${s['service_name']}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    '${s['category']}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Remove skill',
                              onPressed: () async {
                                await ref
                                    .read(dbProvider)
                                    .removeProviderSkill('${s['id']}');
                                await _reload();
                              },
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _AreasSheet extends ConsumerStatefulWidget {
  final List<Map<String, Object?>> areas;
  const _AreasSheet({required this.areas});

  @override
  ConsumerState<_AreasSheet> createState() => _AreasSheetState();
}

class _AreasSheetState extends ConsumerState<_AreasSheet> {
  final _area = TextEditingController();
  bool _saving = false;
  List<Map<String, Object?>> _items = [];

  @override
  void initState() {
    super.initState();
    _items = widget.areas;
  }

  @override
  void dispose() {
    _area.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final uid = ref.read(sessionProvider).userId!;
    final list = await ref.read(dbProvider).getProviderAreas(uid);
    if (mounted) setState(() => _items = list);
  }

  Future<void> _add() async {
    final area = _area.text.trim();
    if (area.length < 2) {
      showServiaSnack(context, 'Enter an area or city name.', error: true);
      return;
    }
    setState(() => _saving = true);
    final db = ref.read(dbProvider);
    final uid = ref.read(sessionProvider).userId!;
    final existing = await db.getProviderAreas(uid);
    if (existing.any(
      (a) => '${a['area_name']}'.toLowerCase() == area.toLowerCase(),
    )) {
      if (mounted) {
        setState(() => _saving = false);
        showServiaSnack(context, 'This area is already added.', error: true);
      }
      return;
    }
    await db.addProviderArea(userId: uid, area: area);
    _area.clear();
    if (mounted) {
      setState(() => _saving = false);
      showServiaSnack(context, 'Service area "$area" added.');
      await _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Service areas',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
          ),
          const SizedBox(height: 2),
          Text(
            'Areas / cities where you can travel for jobs.',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _area,
                  decoration:
                      const InputDecoration(labelText: 'Area / city / pincode'),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: _saving ? null : _add,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _items.isEmpty
                ? const EmptyState(
                    icon: Icons.location_city_rounded,
                    title: 'No service areas yet',
                    subtitle: 'Add at least one area where you can work.',
                  )
                : ListView.separated(
                    itemCount: _items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final a = _items[i];
                      return SoftCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.location_on_outlined,
                                color: ServiaTheme.orange, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${a['area_name']}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Remove area',
                              onPressed: () async {
                                await ref
                                    .read(dbProvider)
                                    .removeProviderArea('${a['id']}');
                                await _reload();
                              },
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _AvailabilitySheet extends ConsumerStatefulWidget {
  final List<Map<String, Object?>> avail;
  const _AvailabilitySheet({required this.avail});

  @override
  ConsumerState<_AvailabilitySheet> createState() => _AvailabilitySheetState();
}

class _AvailabilitySheetState extends ConsumerState<_AvailabilitySheet> {
  final _day = TextEditingController(text: 'Monday');
  final _start = TextEditingController(text: '09:00');
  final _end = TextEditingController(text: '18:00');
  bool _available = true;
  bool _saving = false;
  static const _days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  void dispose() {
    _day.dispose();
    _start.dispose();
    _end.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final day = _day.text.trim();
    final start = _start.text.trim();
    final end = _end.text.trim();
    if (day.length < 3 || start.isEmpty || end.isEmpty) {
      showServiaSnack(context, 'Pick a day and enter start and end times.',
          error: true);
      return;
    }
    setState(() => _saving = true);
    await ref.read(dbProvider).setAvailabilityDay(
          userId: ref.read(sessionProvider).userId!,
          day: day,
          start: start,
          end: end,
          available: _available,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    showServiaSnack(context, 'Availability saved for $day.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        0,
        18,
        12 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Weekly availability',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
          ),
          const SizedBox(height: 2),
          Text(
            'Saved slots are shown to admin and used for scheduling.',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final d in _days)
                ChoicePill(
                  label: d.substring(0, 3),
                  selected: _day.text == d,
                  onTap: () => setState(() => _day.text = d),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _start,
                  decoration: const InputDecoration(labelText: 'Start (HH:MM)'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _end,
                  decoration: const InputDecoration(labelText: 'End (HH:MM)'),
                ),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _available,
            onChanged: (v) => setState(() => _available = v),
            title: const Text('Available on this day'),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save_rounded, size: 18),
              label: const Text('Save day'),
            ),
          ),
          const Divider(height: 18),
          Expanded(
            child: widget.avail.isEmpty
                ? const EmptyState(
                    icon: Icons.event_available_rounded,
                    title: 'No availability set',
                    subtitle: 'Choose a day above and save your working hours.',
                  )
                : ListView.separated(
                    itemCount: widget.avail.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final a = widget.avail[i];
                      final on = a['is_available'] == 1;
                      return SoftCard(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            const Icon(Icons.schedule_rounded,
                                color: ServiaTheme.orange, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${a['day_of_week']}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    '${a['start_time']} - ${a['end_time']}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            StatusBadge(
                              on ? 'ACTIVE' : 'INACTIVE',
                              label: on ? 'AVAILABLE' : 'OFF',
                            ),
                            IconButton(
                              tooltip: 'Edit day',
                              onPressed: () => setState(() {
                                _day.text = '${a['day_of_week']}';
                                _start.text = '${a['start_time']}';
                                _end.text = '${a['end_time']}';
                                _available = on;
                              }),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _DocsSheet extends ConsumerStatefulWidget {
  final List<Map<String, Object?>> docs;
  const _DocsSheet({required this.docs});

  @override
  ConsumerState<_DocsSheet> createState() => _DocsSheetState();
}

class _DocsSheetState extends ConsumerState<_DocsSheet> {
  final _path = TextEditingController();
  String _type = 'ID Proof';
  bool _saving = false;
  List<Map<String, Object?>> _items = [];
  static const _types = [
    'ID Proof',
    'Address Proof',
    'Skill Certificate',
    'Other'
  ];

  @override
  void initState() {
    super.initState();
    _items = widget.docs;
  }

  @override
  void dispose() {
    _path.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final uid = ref.read(sessionProvider).userId!;
    final list = await ref.read(dbProvider).getProviderDocuments(uid);
    if (mounted) setState(() => _items = list);
  }

  Future<void> _add() async {
    final path = _path.text.trim();
    if (path.length < 3) {
      showServiaSnack(
        context,
        'Enter a document note or local file reference.',
        error: true,
      );
      return;
    }
    setState(() => _saving = true);
    await ref.read(dbProvider).addProviderDocument(
          userId: ref.read(sessionProvider).userId!,
          type: _type,
          localPath: path,
        );
    _path.clear();
    if (!mounted) return;
    setState(() => _saving = false);
    showServiaSnack(context, 'Document submitted for admin review.');
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        0,
        18,
        12 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'KYC documents (demo)',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
          ),
          const SizedBox(height: 8),
          const InfoBanner(
            icon: Icons.privacy_tip_outlined,
            title: 'Local references only',
            message:
                'Documents are stored as text notes/local path references in this device\'s SQLite database and reviewed by an admin. Do not enter real sensitive document numbers.',
            color: ServiaTheme.warning,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in _types)
                ChoicePill(
                  label: t,
                  selected: _type == t,
                  onTap: () => setState(() => _type = t),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _path,
                  decoration: const InputDecoration(
                    labelText: 'Local file path / note',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: _saving ? null : _add,
                icon: const Icon(Icons.upload_file_rounded, size: 18),
                label: const Text('Submit'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _items.isEmpty
                ? const EmptyState(
                    icon: Icons.folder_off_outlined,
                    title: 'No documents submitted',
                    subtitle:
                        'Submit at least one ID proof so the admin can verify your profile.',
                  )
                : ListView.separated(
                    itemCount: _items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final d = _items[i];
                      final status = '${d['review_status'] ?? 'PENDING'}';
                      return SoftCard(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.description_outlined,
                                color: ServiaTheme.orange, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${d['document_type']}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${d['local_path']}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  if ('${d['review_note'] ?? ''}'
                                      .trim()
                                      .isNotEmpty)
                                    Text(
                                      'Admin note: ${d['review_note']}',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  Text(
                                    fmtDate('${d['created_at']}'),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            StatusBadge(status),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
