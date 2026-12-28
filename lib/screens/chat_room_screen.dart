import 'dart:async';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:firebase_backend_training/api/api_service.dart';
import 'package:firebase_backend_training/models/chat.dart';
import 'package:firebase_backend_training/notification_service.dart';
import 'package:firebase_backend_training/utils/chat_format.dart';
import 'package:firebase_backend_training/widgets/chat_widgets.dart';
import 'package:firebase_backend_training/widgets/chat_background.dart';
import 'package:url_launcher/url_launcher.dart';

/// [Materi 10] Ruang chat (seperti layar percakapan WhatsApp).
class ChatRoomScreen extends StatefulWidget {
  final int chatId;
  final String title;
  final int avatarSeed;
  final String? peerPhone;
  final DateTime? peerLastSeen;

  const ChatRoomScreen({
    super.key,
    required this.chatId,
    required this.title,
    this.avatarSeed = 0,
    this.peerPhone,
    this.peerLastSeen,
  });

  static int? activeChatId;

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> with WidgetsBindingObserver {
  static const _pollInterval = Duration(seconds: 5);

  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _random = Random();

  final List<ChatMessage> _messages = [];
  int _deliveredUpTo = 0;
  int _readUpTo = 0;
  bool _hasMore = false;

  bool _loading = true;
  String? _error;
  bool _fetching = false;
  bool _loadingOlder = false;

  Timer? _pollTimer;
  StreamSubscription? _pushSub;

  @override
  void initState() {
    super.initState();
    ChatRoomScreen.activeChatId = widget.chatId;
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_onScroll);
    _pushSub = NotificationService.onForegroundMessage.listen((message) {
      final data = message.data;
      if (data['chat_id'] == '${widget.chatId}') _fetchNew();
    });
    _loadInitial();
  }

  @override
  void dispose() {
    if (ChatRoomScreen.activeChatId == widget.chatId) ChatRoomScreen.activeChatId = null;
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _pushSub?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ChatRoomScreen.activeChatId = widget.chatId;
      _fetchNew();
      _startPolling();
    } else if (state == AppLifecycleState.paused) {
      ChatRoomScreen.activeChatId = null;
      _pollTimer?.cancel();
    }
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(_pollInterval, (_) => _fetchNew());
  }

  Future<void> _loadInitial() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _waitForLogin();
      final page = await ApiService.getMessages(widget.chatId);
      if (!mounted) return;
      setState(() {
        _messages
          ..clear()
          ..addAll(page.messages);
        _deliveredUpTo = page.deliveredUpTo;
        _readUpTo = page.readUpTo;
        _hasMore = page.hasMore;
        _loading = false;
      });
      _markRead();
      _startPolling();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  Future<void> _waitForLogin() async {
    if (FirebaseAuth.instance.currentUser != null) return;
    await FirebaseAuth.instance
        .authStateChanges()
        .firstWhere((user) => user != null)
        .timeout(const Duration(seconds: 5), onTimeout: () => null);
  }

  int get _lastServerId {
    for (final m in _messages.reversed) {
      if (m.id != null) return m.id!;
    }
    return 0;
  }

  Future<void> _fetchNew() async {
    if (_fetching || _loading || !mounted) return;
    _fetching = true;
    try {
      final page = await ApiService.getMessages(widget.chatId, afterId: _lastServerId);
      if (!mounted) return;
      var adaPesanMasuk = false;
      setState(() {
        for (final m in page.messages) {
          if (_mergeFromServer(m) && !m.isMine) adaPesanMasuk = true;
        }
        _deliveredUpTo = page.deliveredUpTo;
        _readUpTo = page.readUpTo;
      });
      if (adaPesanMasuk) _markRead();
    } on ApiException catch (e) {
      debugPrint('[CHAT] Gagal mengambil pesan baru: $e');
    } finally {
      _fetching = false;
    }
  }

  bool _mergeFromServer(ChatMessage m) {
    if (_messages.any((x) => x.id == m.id)) return false;
    final i = _messages.indexWhere((x) => x.id == null && x.clientId != null && x.clientId == m.clientId);
    if (i >= 0) {
      _messages[i] = m;
      return false;
    }
    _messages.add(m);
    return true;
  }

  void _onScroll() {
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 200) _loadOlder();
  }

  Future<void> _loadOlder() async {
    if (!_hasMore || _loadingOlder || _messages.isEmpty || _messages.first.id == null) return;
    setState(() => _loadingOlder = true);
    try {
      final page = await ApiService.getMessages(widget.chatId, beforeId: _messages.first.id);
      if (!mounted) return;
      setState(() {
        _messages.insertAll(0, page.messages);
        _hasMore = page.hasMore;
      });
    } on ApiException catch (e) {
      debugPrint('[CHAT] Gagal memuat pesan lama: $e');
    } finally {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

    Future<void> _markRead() async {
    try {
      await ApiService.markChatRead(widget.chatId);
    } on ApiException catch (e) {
      debugPrint('[CHAT] Gagal menandai dibaca: $e');
    }
  }

  String _newClientId() =>
      '${DateTime.now().microsecondsSinceEpoch}-${_random.nextInt(1 << 32)}';

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _input.clear();

    final pending = ChatMessage.pending(
      conversationId: widget.chatId,
      body: text,
      clientId: _newClientId(),
    );
    setState(() => _messages.add(pending));
    _scrollToBottom();
    await _deliver(pending);
  }

  Future<void> _deliver(ChatMessage pending) async {
    try {
      final saved = await ApiService.sendMessage(widget.chatId, pending.body, pending.clientId!);
      if (!mounted) return;
      setState(() {
        final i = _messages.indexWhere((m) => m.clientId == pending.clientId && m.id == null);
        if (i >= 0) {
          _messages[i] = saved;
        } else {
          _mergeFromServer(saved);
        }
      });
    } on ApiException catch (e) {
      debugPrint('[CHAT] Gagal mengirim: $e');
      if (!mounted) return;
      setState(() {
        final i = _messages.indexWhere((m) => m.clientId == pending.clientId && m.id == null);
        if (i >= 0) _messages[i] = pending.copyWith(localStatus: MessageStatus.failed);
      });
    }
  }

  void _retry(ChatMessage failed) {
    final again = failed.copyWith(localStatus: MessageStatus.sending);
    setState(() {
      final i = _messages.indexOf(failed);
      if (i >= 0) _messages[i] = again;
    });
    _deliver(again);
  }

  void _scrollToBottom() {
    if (_scroll.hasClients) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ChatColors.background,
      appBar: AppBar(
        backgroundColor: ChatColors.primary,
        foregroundColor: Colors.white,
        titleSpacing: 0,
        title: Row(
          children: [
            ChatAvatar(name: widget.title, seed: widget.avatarSeed, radius: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.title, overflow: TextOverflow.ellipsis),
                  if (formatStatusOnline(widget.peerLastSeen).isNotEmpty)
                    Text(
                      formatStatusOnline(widget.peerLastSeen),
                      style: const TextStyle(fontSize: 12, color: Colors.white70),
                    ),
                ],
              ),
            ),Expanded(child: Text(widget.title, overflow: TextOverflow.ellipsis)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Telepon',
            icon: const Icon(Icons.call),
            onPressed: () async {
              final phone = widget.peerPhone;
              if (phone == null || phone.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('Nomor HP kontak belum tersedia')),
                );
                return;
              }
              await launchUrl(Uri(scheme: 'tel', path: phone));
            },
          ),
        ],
      ),
      body: ChatBackground(
        child: Column(
          children: [
            Expanded(child: _buildMessages()),
            _buildInput(),
          ],
        ),
      ),
    );
  }

  Widget _buildMessages() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: _loadInitial, child: const Text('Coba lagi')),
            ],
          ),
        ),
      );
    }
    if (_messages.isEmpty) {
      return const Center(
        child: Text('Belum ada pesan.\nSapa duluan! 👋', textAlign: TextAlign.center),
      );
    }

    final rows = <Widget>[];
    for (var i = 0; i < _messages.length; i++) {
      final m = _messages[i];
      if (i == 0 || !hariSama(_messages[i - 1].createdAt, m.createdAt)) {
        rows.add(DateChip(date: m.createdAt));
      }
      rows.add(MessageBubble(
        message: m,
        status: m.isMine ? m.statusWith(deliveredUpTo: _deliveredUpTo, readUpTo: _readUpTo) : null,
        onRetry: () => _retry(m),
      ));
    }
    if (_loadingOlder) {
      rows.insert(0, const Padding(
        padding: EdgeInsets.all(8),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ));
    }
    final reversed = rows.reversed.toList();

    return ListView.builder(
      controller: _scroll,
      reverse: true,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: reversed.length,
      itemBuilder: (_, i) => reversed[i],
    );
  }

  Widget _buildInput() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: 2000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Ketik pesan',
                    border: InputBorder.none,
                    counterText: '',
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            FloatingActionButton.small(
              heroTag: 'send',
              backgroundColor: ChatColors.primary,
              foregroundColor: Colors.white,
              onPressed: _send,
              child: const Icon(Icons.send),
            ),
          ],
        ),
      ),
    );
  }
}