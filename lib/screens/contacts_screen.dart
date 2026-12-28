import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_backend_training/api/api_service.dart';
import 'package:firebase_backend_training/models/chat.dart';
import 'package:firebase_backend_training/screens/chat_room_screen.dart';
import 'package:firebase_backend_training/widgets/chat_widgets.dart';

/// [Materi 10] Pilih kontak untuk memulai chat → GET /api/me/contacts
class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  late Future<List<ChatUser>> _future;
  Timer? _debounce;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _future = ApiService.getContacts();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearch(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      setState(() => _future = ApiService.getContacts(search: text.trim()));
    });
  }

  Future<void> _start(ChatUser user) async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final chat = await ApiService.openChat(user.id);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => ChatRoomScreen(
            chatId: chat.id,
            title: chat.title,
            avatarSeed: user.id,
            peerPhone: user.phone,
            peerLastSeen: user.lastSeenAt,
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _opening = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: ChatColors.primary,
        foregroundColor: Colors.white,
        title: const Text('Pilih kontak'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              onChanged: _onSearch,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Cari nama, email, atau NIM',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          if (_opening) const LinearProgressIndicator(),
          Expanded(
            child: FutureBuilder<List<ChatUser>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text(snapshot.error.toString()));
                }
                final users = snapshot.data!;
                if (users.isEmpty) {
                  return const Center(child: Text('Kontak tidak ditemukan'));
                }
                return ListView.builder(
                  itemCount: users.length,
                  itemBuilder: (_, i) {
                    final u = users[i];
                    final info = [u.nim, u.prodi].whereType<String>().join(' • ');
                    return ListTile(
                      leading: ChatAvatar(name: u.displayName, seed: u.id),
                      title: Text(u.displayName),
                      subtitle: Text(info.isEmpty ? u.email : info),
                      trailing: u.role == 'mahasiswa'
                          ? null
                          : Chip(label: Text(u.role), visualDensity: VisualDensity.compact),
                      onTap: () => _start(u),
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