import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_backend_training/api/api_service.dart';
import 'package:firebase_backend_training/models/chat.dart';
import 'package:firebase_backend_training/notification_service.dart';
import 'package:firebase_backend_training/screens/chat_room_screen.dart';
import 'package:firebase_backend_training/screens/contacts_screen.dart';
import 'package:firebase_backend_training/utils/chat_format.dart';
import 'package:firebase_backend_training/widgets/chat_widgets.dart';

/// [Materi 10] Daftar percakapan → GET /api/me/chats
/// Diperbarui saat: dibuka, tarik-ke-bawah, ada push chat, dan setiap 10 detik.
class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  ChatList? _data;
  String? _error;
  Timer? _pollTimer;
  StreamSubscription? _pushSub;

  @override
  void initState() {
    super.initState();
    _load();
    _pollTimer = Timer.periodic(const Duration(seconds: 10), (_) => _load());
    _pushSub = NotificationService.onForegroundMessage.listen((message) {
      final type = message.data['type'];
      if (type == 'chat' || type == 'chat_read') _load();
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _pushSub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await ApiService.getChats();
      if (mounted) {
        setState(() {
          _data = data;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _open(Conversation c) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatRoomScreen(
          chatId: c.id,
          title: c.title,
          avatarSeed: c.peer?.id ?? c.id,
          peerPhone: c.peer?.phone,
          peerLastSeen: c.peer?.lastSeenAt,
        ),
      ),
    );
    _load();
  }

  Future<void> _newChat() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ContactsScreen()),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: ChatColors.primary,
        foregroundColor: Colors.white,
        title: const Text('Chat'),
      ),
      body: RefreshIndicator(onRefresh: _load, child: _buildBody()),
      floatingActionButton: FloatingActionButton(
        backgroundColor: ChatColors.accent,
        foregroundColor: Colors.white,
        tooltip: 'Chat baru',
        onPressed: _newChat,
        child: const Icon(Icons.chat),
      ),
    );
  }

  Widget _buildBody() {
    if (_data == null && _error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_data == null) {
      return ListView(children: [
        const SizedBox(height: 120),
        const Icon(Icons.cloud_off, size: 64, color: Colors.grey),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(_error!, textAlign: TextAlign.center),
        ),
        Center(child: ElevatedButton(onPressed: _load, child: const Text('Coba lagi'))),
      ]);
    }
    final items = _data!.items;
    if (items.isEmpty) {
      return ListView(children: const [
        SizedBox(height: 120),
        Icon(Icons.forum_outlined, size: 72, color: Colors.grey),
        SizedBox(height: 12),
        Text('Belum ada percakapan.\nTekan tombol hijau untuk mulai chat.',
            textAlign: TextAlign.center),
      ]);
    }
    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (_, _) => const Divider(height: 1, indent: 80),
      itemBuilder: (_, i) => _tile(items[i]),
    );
  }

  Widget _tile(Conversation c) {
    final last = c.lastMessage;
    final unread = c.unreadCount > 0;
    final status = c.lastMessageStatus;

    return ListTile(
      onTap: () => _open(c),
      leading: ChatAvatar(name: c.title, seed: c.peer?.id ?? c.id),
      title: Text(c.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Row(
        children: [
          if (status != null) ...[StatusTick(status: status), const SizedBox(width: 3)],
          Expanded(
            child: Text(last?.body ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: unread ? FontWeight.w600 : FontWeight.normal)),
          ),
        ],
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (last != null)
            Text(formatWaktuDaftar(last.createdAt),
                style: TextStyle(fontSize: 12, color: unread ? ChatColors.accent : Colors.grey)),
          const SizedBox(height: 4),
          if (unread)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: ChatColors.accent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text('${c.unreadCount}',
                  style: const TextStyle(color: Colors.white, fontSize: 12)),
            ),
        ],
      ),
    );
  }
}