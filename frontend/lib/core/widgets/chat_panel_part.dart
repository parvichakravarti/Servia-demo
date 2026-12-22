part of 'shared_sheets.dart';

class ChatPanel extends ConsumerStatefulWidget {
  final Map<String, Object?> booking;
  final bool asCustomer;
  const ChatPanel({
    super.key,
    required this.booking,
    required this.asCustomer,
  });

  @override
  ConsumerState<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends ConsumerState<ChatPanel> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  String? _conversationId;
  List<Map<String, Object?>> _messages = [];
  bool _loading = true;
  bool _sending = false;
  String? _error;

  int? get _customerId => (widget.booking['customer_user_id'] as num?)?.toInt();
  int? get _providerId => (widget.booking['provider_user_id'] as num?)?.toInt();

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final cid = _customerId;
    final pid = _providerId;
    if (cid == null || pid == null) {
      setState(() {
        _loading = false;
        _error = 'Chat becomes available once a provider is assigned.';
      });
      return;
    }
    final db = ref.read(dbProvider);
    final conv = await db.getOrCreateConversation(
      bookingId: '${widget.booking['id']}',
      customerUserId: cid,
      providerUserId: pid,
    );
    final id = '${conv['id']}';
    await _reload(id);
    setState(() => _conversationId = id);
  }

  Future<void> _reload(String conversationId) async {
    final db = ref.read(dbProvider);
    final uid = ref.read(sessionProvider).userId;
    await db.markChatRead(conversationId, uid ?? 0);
    final messages = await db.getChatMessages(conversationId);
    if (!mounted) return;
    setState(() {
      _messages = messages;
      _loading = false;
      _error = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    final convId = _conversationId;
    if (text.isEmpty || convId == null || _sending) return;
    setState(() => _sending = true);
    final uid = ref.read(sessionProvider).userId!;
    try {
      await ref.read(dbProvider).sendChatMessage(
            conversationId: convId,
            senderUserId: uid,
            senderRole: widget.asCustomer ? 'customer' : 'provider',
            message: text,
          );
      _controller.clear();
      await _reload(convId);
    } catch (e) {
      if (mounted) {
        showServiaSnack(context, 'Could not send message: $e', error: true);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final uid = ref.read(sessionProvider).userId ?? 0;
    final otherName = widget.asCustomer
        ? '${widget.booking['provider_name'] ?? 'Provider'}'
        : '${widget.booking['customer_name'] ?? 'Customer'}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AvatarInitials(name: otherName, size: 38),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Chat with $otherName',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      '${widget.booking['service_name']} • Local SQLite chat (demo, not real-time push)',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: _conversationId == null
                    ? null
                    : () => _reload(_conversationId!),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? EmptyState(
                        icon: Icons.chat_bubble_outline,
                        title: 'Chat unavailable',
                        subtitle: _error!,
                      )
                    : _messages.isEmpty
                        ? const EmptyState(
                            icon: Icons.chat_bubble_outline,
                            title: 'No messages yet',
                            subtitle:
                                'Send a message to coordinate arrival, gate access or service details.',
                          )
                        : ListView.builder(
                            controller: _scroll,
                            itemCount: _messages.length,
                            itemBuilder: (context, i) {
                              final m = _messages[i];
                              final mine =
                                  (m['sender_user_id'] as num?)?.toInt() == uid;
                              return Align(
                                alignment: mine
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 9,
                                  ),
                                  constraints: BoxConstraints(
                                    maxWidth:
                                        MediaQuery.sizeOf(context).width * 0.72,
                                  ),
                                  decoration: BoxDecoration(
                                    color: mine
                                        ? scheme.primary
                                        : scheme.surfaceContainerHigh,
                                    borderRadius: BorderRadius.only(
                                      topLeft: const Radius.circular(16),
                                      topRight: const Radius.circular(16),
                                      bottomLeft:
                                          Radius.circular(mine ? 16 : 4),
                                      bottomRight:
                                          Radius.circular(mine ? 4 : 16),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: mine
                                        ? CrossAxisAlignment.end
                                        : CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${m['message']}',
                                        style: TextStyle(
                                          color: mine
                                              ? scheme.onPrimary
                                              : scheme.onSurface,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${m['sender_role']} • ${fmtDate('${m['created_at']}')}',
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          color: mine
                                              ? scheme.onPrimary
                                                  .withValues(alpha: 0.8)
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
          if (_conversationId != null) ...[
            const SizedBox(height: 6),
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final q in const [
                    'On my way',
                    'I have arrived',
                    'Please share the landmark',
                    'Work completed, thank you!',
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(
                        label: Text(q, style: const TextStyle(fontSize: 11)),
                        onPressed: () {
                          _controller.text = q;
                          _controller.selection = TextSelection.fromPosition(
                            TextPosition(offset: _controller.text.length),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    minLines: 1,
                    maxLines: 3,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: const InputDecoration(
                      hintText: 'Type a message...',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _sending ? null : _send,
                  icon: const Icon(Icons.send_rounded),
                  tooltip: 'Send',
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Support panel (used as modal sheet for customers/providers and as an
// Admin page tab)
// ---------------------------------------------------------------------------

Future<void> showSupportSheet(
  BuildContext context, {
  required String role,
  int? userId,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.82,
        child: SupportPanel(role: role, userId: userId),
      ),
    ),
  );
}
