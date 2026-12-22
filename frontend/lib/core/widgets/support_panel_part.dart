part of 'shared_sheets.dart';

class SupportPanel extends ConsumerStatefulWidget {
  final String role;
  final int? userId;
  final bool allTickets;

  const SupportPanel({
    super.key,
    required this.role,
    this.userId,
    this.allTickets = false,
  });

  @override
  ConsumerState<SupportPanel> createState() => _SupportPanelState();
}

class _SupportPanelState extends ConsumerState<SupportPanel> {
  final _reply = TextEditingController();
  List<Map<String, Object?>> _tickets = [];
  List<Map<String, Object?>> _messages = [];
  Map<String, Object?>? _selected;
  bool _loading = true;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _loadTickets();
  }

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _loadTickets() async {
    final list = await ref
        .read(dbProvider)
        .supportTickets(userId: widget.allTickets ? null : widget.userId);
    if (!mounted) return;
    setState(() {
      _tickets = list;
      _loading = false;
      if (_selected != null) {
        final updated = list.where((t) => t['id'] == _selected!['id']);
        if (updated.isNotEmpty) _selected = updated.first;
      }
    });
  }

  Future<void> _openTicket(Map<String, Object?> t) async {
    final msgs = await ref.read(dbProvider).supportMessages('${t['id']}');
    if (!mounted) return;
    setState(() {
      _selected = t;
      _messages = msgs;
    });
  }

  Future<void> _reloadThread() async {
    final t = _selected;
    if (t == null) return;
    final db = ref.read(dbProvider);
    final msgs = await db.supportMessages('${t['id']}');
    if (!mounted) return;
    setState(() => _messages = msgs);
    await _loadTickets();
  }

  Future<void> _sendReply() async {
    final t = _selected;
    final text = _reply.text.trim();
    if (t == null || text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final db = ref.read(dbProvider);
    try {
      await db.addSupportMessage(
        id: db.newId(),
        ticketId: '${t['id']}',
        senderRole: widget.role,
        message: text,
      );
      if (widget.role == 'admin' && '${t['status']}' == 'OPEN') {
        await db.updateTicketStatus('${t['id']}', 'IN_PROGRESS');
      }
      _reply.clear();
      await _reloadThread();
    } catch (e) {
      if (mounted) {
        showServiaSnack(context, 'Could not send reply: $e', error: true);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _setStatus(String status) async {
    final t = _selected;
    if (t == null) return;
    await ref.read(dbProvider).updateTicketStatus('${t['id']}', status);
    await _reloadThread();
    if (mounted) showServiaSnack(context, 'Ticket marked $status.');
  }

  Future<void> _createTicket() async {
    final subject = TextEditingController();
    final desc = TextEditingController();
    String category = 'Booking';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('New support ticket'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: subject,
                  decoration: const InputDecoration(labelText: 'Subject'),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final c in const [
                      'Booking',
                      'Payment',
                      'Provider',
                      'App',
                      'Other',
                    ])
                      ChoicePill(
                        label: c,
                        selected: category == c,
                        onTap: () => setD(() => category = c),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: desc,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Description'),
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
              child: const Text('Submit ticket'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    if (subject.text.trim().length < 3 || desc.text.trim().length < 5) {
      if (mounted) {
        showServiaSnack(
            context, 'Please add a subject and a short description.',
            error: true);
      }
      return;
    }
    await ref.read(dbProvider).createSupportTicket(
          id: ref.read(dbProvider).newId(),
          userId: widget.userId,
          subject: subject.text.trim(),
          category: category,
          description: desc.text.trim(),
        );
    await _loadTickets();
    if (mounted) showServiaSnack(context, 'Support ticket created.');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected = _selected;
    if (selected != null) {
      return _threadView(selected, scheme);
    }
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
                      widget.role == 'admin'
                          ? 'Support tickets'
                          : 'Help & support',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      widget.role == 'admin'
                          ? 'Reply to tickets, move them through In progress → Resolved → Closed.'
                          : 'Raise a ticket and chat with the Servia support team.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.role != 'admin')
                ElevatedButton.icon(
                  onPressed: _createTicket,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('New'),
                ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: () {
                  _loadTickets();
                  if (selected != null) _reloadThread();
                },
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _tickets.isEmpty
                    ? EmptyState(
                        icon: Icons.support_agent_rounded,
                        title: 'No support tickets',
                        subtitle: widget.role == 'admin'
                            ? 'Tickets raised by customers and providers will show up here.'
                            : 'Need help with a booking or payment? Create a ticket and our team will reply here.',
                        actionLabel:
                            widget.role == 'admin' ? null : 'Create ticket',
                        onAction: widget.role == 'admin' ? null : _createTicket,
                      )
                    : ListView.separated(
                        itemCount: _tickets.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, i) {
                          final t = _tickets[i];
                          return SoftCard(
                            padding: const EdgeInsets.all(13),
                            onTap: () => _openTicket(t),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${t['subject']}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                          StatusBadge('${t['status']}'),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${t['category']} • ${fmtDate('${t['created_at']}')}'
                                        '${widget.role == 'admin' ? ' • User #${t['user_id'] ?? '-'}' : ''}',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${t['description']}',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.chevron_right),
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

  Widget _threadView(Map<String, Object?> t, ColorScheme scheme) {
    final status = '${t['status']}';
    final closed = status == 'CLOSED';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Back to tickets',
                onPressed: () => setState(() {
                  _selected = null;
                  _messages = [];
                }),
                icon: const Icon(Icons.arrow_back),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${t['subject']}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      '${t['category']} • Ticket ${shortId('${t['id']}')}',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              StatusBadge(status),
            ],
          ),
          const SizedBox(height: 8),
          SoftCard(
            padding: const EdgeInsets.all(12),
            child: Text(
              '${t['description']}',
              style: TextStyle(
                fontSize: 12.5,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          if (widget.role == 'admin') ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoicePill(
                  label: 'In progress',
                  icon: Icons.autorenew,
                  selected: status == 'IN_PROGRESS',
                  onTap: () => _setStatus('IN_PROGRESS'),
                ),
                ChoicePill(
                  label: 'Resolved',
                  icon: Icons.check_circle_outline,
                  selected: status == 'RESOLVED',
                  onTap: () => _setStatus('RESOLVED'),
                ),
                ChoicePill(
                  label: 'Closed',
                  icon: Icons.lock_outline,
                  selected: status == 'CLOSED',
                  onTap: () => _setStatus('CLOSED'),
                ),
              ],
            ),
          ] else if (!closed) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: () => _setStatus('CLOSED'),
                icon: const Icon(Icons.lock_outline, size: 16),
                label: const Text('Close ticket'),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Expanded(
            child: _messages.isEmpty
                ? Center(
                    child: Text(
                      'No replies yet. Start the conversation below.',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  )
                : ListView.builder(
                    itemCount: _messages.length,
                    itemBuilder: (context, i) {
                      final m = _messages[i];
                      final mine = '${m['sender_role']}' == widget.role;
                      return Align(
                        alignment:
                            mine ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.sizeOf(context).width * 0.75,
                          ),
                          decoration: BoxDecoration(
                            color: mine
                                ? scheme.primary
                                : scheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${m['message']}',
                                style: TextStyle(
                                  color: mine
                                      ? scheme.onPrimary
                                      : scheme.onSurface,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${m['sender_role']} • ${fmtDate('${m['created_at']}')}',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  color: mine
                                      ? scheme.onPrimary.withValues(alpha: 0.8)
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (!closed) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _reply,
                    minLines: 1,
                    maxLines: 3,
                    onSubmitted: (_) => _sendReply(),
                    decoration: InputDecoration(
                      hintText: widget.role == 'admin'
                          ? 'Write a reply to the user...'
                          : 'Write a message to support...',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Send reply',
                  onPressed: _sending ? null : _sendReply,
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ] else
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'This ticket is closed. Create a new ticket if you still need help.',
                style: TextStyle(
                  fontSize: 12,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
