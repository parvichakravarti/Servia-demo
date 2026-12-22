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
  bool _picking = false;
  String? _pendingImage;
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

  Future<void> _pickImage() async {
    if (_picking || _sending) return;
    setState(() => _picking = true);
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 900,
        imageQuality: 70,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) return;
      if (bytes.length > 600 * 1024) {
        if (mounted) {
          showServiaSnack(
            context,
            'That image is too large for local chat (max ~600 KB compressed).',
            error: true,
          );
        }
        return;
      }
      final mime = picked.mimeType ??
          (picked.name.toLowerCase().endsWith('.png')
              ? 'image/png'
              : 'image/jpeg');
      final data = 'data:$mime;base64,${base64Encode(bytes)}';
      if (mounted) setState(() => _pendingImage = data);
    } catch (e) {
      if (mounted) {
        showServiaSnack(
          context,
          'Could not pick an image on this platform: $e',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    final attachment = _pendingImage;
    final convId = _conversationId;
    if ((text.isEmpty && attachment == null) || convId == null || _sending) {
      return;
    }
    setState(() => _sending = true);
    final uid = ref.read(sessionProvider).userId!;
    try {
      await ref.read(dbProvider).sendChatMessage(
            conversationId: convId,
            senderUserId: uid,
            senderRole: widget.asCustomer ? 'customer' : 'provider',
            message: text,
            attachmentPath: attachment,
            messageType: attachment != null && text.isEmpty ? 'image' : 'text',
          );
      _controller.clear();
      if (mounted) setState(() => _pendingImage = null);
      await _reload(convId);
    } catch (e) {
      if (mounted) {
        showServiaSnack(context, 'Could not send message: $e', error: true);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Uint8List? _decodeDataImage(String? path) {
    if (path == null || !path.startsWith('data:')) return null;
    final comma = path.indexOf(',');
    if (comma < 0) return null;
    try {
      return base64Decode(path.substring(comma + 1));
    } catch (_) {
      return null;
    }
  }

  Widget _imagePreview(String path,
      {double? height, BoxFit fit = BoxFit.cover}) {
    final bytes = _decodeDataImage(path);
    if (bytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.memory(
          bytes,
          height: height,
          fit: fit,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => _imageFallback(),
        ),
      );
    }
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.network(
          path,
          height: height,
          fit: fit,
          errorBuilder: (_, __, ___) => _imageFallback(),
        ),
      );
    }
    return _imageFallback();
  }

  Widget _imageFallback() {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.image_outlined, size: 18, color: scheme.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(
            'Attached image',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  String _roleLabel(String role) => switch (role) {
        'customer' => widget.asCustomer ? 'You' : 'Customer',
        'provider' => widget.asCustomer ? 'Provider' : 'You',
        _ => role,
      };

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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      '${widget.booking['service_name']} • Local SQLite chat (demo, not real-time push)',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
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
                            itemBuilder: (context, i) => _buildMessage(
                              context,
                              _messages[i],
                              uid,
                              scheme,
                            ),
                          ),
          ),
          if (_conversationId != null) ...[
            if (_pendingImage != null) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      SizedBox(
                        width: 66,
                        height: 54,
                        child: _imagePreview(_pendingImage!),
                      ),
                      Positioned(
                        right: -10,
                        top: -10,
                        child: IconButton(
                          tooltip: 'Remove image',
                          visualDensity: VisualDensity.compact,
                          iconSize: 18,
                          onPressed: _sending
                              ? null
                              : () => setState(() => _pendingImage = null),
                          icon: const Icon(Icons.cancel_rounded),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Photo ready to send. Add a caption or tap send.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ],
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
                IconButton.filledTonal(
                  tooltip: 'Attach image',
                  onPressed: (_sending || _picking) ? null : _pickImage,
                  icon: _picking
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.add_photo_alternate_outlined),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    minLines: 1,
                    maxLines: 3,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: InputDecoration(
                      hintText: _pendingImage == null
                          ? 'Type a message...'
                          : 'Add a caption (optional)...',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _sending ? null : _send,
                  icon: _sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send_rounded),
                  tooltip: 'Send',
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMessage(
    BuildContext context,
    Map<String, Object?> m,
    int uid,
    ColorScheme scheme,
  ) {
    final type = '${m['message_type'] ?? 'text'}';
    final senderId = (m['sender_user_id'] as num?)?.toInt();
    if (type == 'system' || senderId == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10, top: 2),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.info_outline_rounded,
                    size: 13, color: scheme.onSurfaceVariant),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    '${m['message']}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final mine = senderId == uid;
    final attachment = '${m['attachment_path'] ?? ''}'.trim();
    final isImage = type == 'image' && attachment.isNotEmpty;
    final text = '${m['message'] ?? ''}';
    final isRead = m['is_read'] == 1;
    final metaColor = mine
        ? scheme.onPrimary.withValues(alpha: 0.82)
        : scheme.onSurfaceVariant;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.76,
        ),
        decoration: BoxDecoration(
          color: mine ? scheme.primary : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(mine ? 16 : 4),
            bottomRight: Radius.circular(mine ? 4 : 16),
          ),
        ),
        child: Column(
          crossAxisAlignment:
              mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (isImage) ...[
              ConstrainedBox(
                constraints:
                    const BoxConstraints(maxHeight: 190, maxWidth: 230),
                child: _imagePreview(attachment, height: 160),
              ),
              if (text.isNotEmpty && text != 'Photo') const SizedBox(height: 6),
            ],
            if (text.isNotEmpty && !(isImage && text == 'Photo'))
              Text(
                text,
                style: TextStyle(
                  color: mine ? scheme.onPrimary : scheme.onSurface,
                  fontSize: 13.5,
                ),
              ),
            const SizedBox(height: 3),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    '${_roleLabel('${m['sender_role']}')} • ${fmtDate('${m['created_at']}')}',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 9.5, color: metaColor),
                  ),
                ),
                if (mine) ...[
                  const SizedBox(width: 4),
                  Icon(
                    isRead ? Icons.done_all_rounded : Icons.done_rounded,
                    size: 13,
                    color: isRead
                        ? (mine ? scheme.onPrimary : scheme.primary)
                        : metaColor,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
