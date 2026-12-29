import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:firebase_backend_training/api/api_service.dart';
import 'package:firebase_backend_training/models/activity.dart';
import 'package:firebase_backend_training/models/user_profile.dart';
import 'package:firebase_backend_training/notification_detail_screen.dart';
import 'package:firebase_backend_training/notification_service.dart';
import 'package:firebase_backend_training/screens/chat_list_screen.dart';
import 'package:firebase_backend_training/screens/chat_room_screen.dart';
import 'package:firebase_backend_training/screens/contacts_screen.dart';
import 'package:firebase_backend_training/screens/inbox_screen.dart';
import 'package:firebase_backend_training/screens/profile_screen.dart';
import 'package:firebase_backend_training/utils/chat_format.dart';
import 'package:firebase_backend_training/widgets/dashboard_widgets.dart';
import 'package:firebase_backend_training/models/run.dart';
import 'package:firebase_backend_training/screens/run_history_screen.dart';
import 'package:firebase_backend_training/screens/run_screen.dart';

/// Dashboard setelah login (desain baru ala WhatsApp).
class DashboardScreen extends StatefulWidget {
  final User user;
  const DashboardScreen({super.key, required this.user});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<UserProfile> _profileFuture;
  UserProfile? _profile;
  int _unread = 0;
  int _chatUnread = 0;
  int _chatCount = 0;
  int _notifTotal = 0;
  List<RecentActivity> _activities = [];
  RunTotals _runTotals = const RunTotals();
  StreamSubscription? _messageSub;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _profileFuture = _syncWithBackend();
    _messageSub =
        NotificationService.onForegroundMessage.listen((_) => _loadSummary());
    _timer = Timer.periodic(
        const Duration(seconds: 30), (_) => _loadSummary());
  }

  @override
  void dispose() {
    _messageSub?.cancel();
    _timer?.cancel();
    super.dispose();
  }

  Future<UserProfile> _syncWithBackend() async {
    final profile = await ApiService.login();
    _profile = profile;
    try {
      final token = await NotificationService.getToken();
      if (token != null) await ApiService.registerDevice(token);
    } on ApiException catch (e) {
      debugPrint('[API] Gagal mendaftarkan device: $e');
    }
    await _loadSummary();
    return profile;
  }

  Future<void> _loadSummary() async {
    try {
      final page = await ApiService.getNotifications();
      final chats = await ApiService.getChats();
      final runs = await ApiService.getRuns(limit: 1);
      if (!mounted) return;
      setState(() {
        _unread = page.unreadCount;
        _notifTotal = page.items.length;
        _chatUnread = chats.totalUnread;
        _chatCount = chats.items.length;
        _activities = RecentActivity.merge(chats.items, page.items);
        _runTotals = runs.totals;
      });
    } on ApiException catch (e) {
      debugPrint('[API] Gagal memuat ringkasan dashboard: $e');
    }
  }

  void _retry() {
    setState(() {
      _profileFuture = _syncWithBackend();
    });
  }

  Future<void> _logout() async {
    try {
      final token = await NotificationService.getToken();
      if (token != null) await ApiService.unregisterDevice(token);
    } on ApiException catch (e) {
      debugPrint('[API] Gagal menghapus device: $e');
    }
    await FirebaseAuth.instance.signOut();
  }

  Future<void> _openProfile(UserProfile profile) async {
    final updated = await Navigator.push<UserProfile>(
      context,
      MaterialPageRoute(builder: (_) => ProfileScreen(profile: profile)),
    );
    if (updated != null) {
      _profile = updated;
      setState(() => _profileFuture = Future.value(updated));
    }
    _loadSummary();
  }

  Future<void> _openInbox() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const InboxScreen()),
    );
    _loadSummary();
  }

  Future<void> _openChats() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ChatListScreen()),
    );
    _loadSummary();
  }

  Future<void> _openContacts() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ContactsScreen()),
    );
    _loadSummary();
  }

  Future<void> _openRun() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const RunScreen()),
    );
    _loadSummary();
  }

  Future<void> _openRunHistory() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const RunHistoryScreen()),
    );
    _loadSummary();
  }

  Future<void> _openActivity(RecentActivity a) async {
    if (a.isChat && a.conversation != null) {
      final c = a.conversation!;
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
    } else if (a.notification != null) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              NotificationDetailScreen(data: a.notification!.toDetailMap()),
        ),
      );
    }
    _loadSummary();
  }

  Future<void> _markAllRead() async {
    try {
      await ApiService.markAllAsRead();
      await _loadSummary();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Semua notifikasi ditandai dibaca')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _showInfo() async {
    final token = await NotificationService.getToken();
    if (!mounted) return;
    final p = _profile;
    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              p?.displayName ?? widget.user.email ?? '-',
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(p?.email ?? widget.user.email ?? '-'),
            const Divider(height: 32),
            const Text('Info teknis: FCM Token',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            SelectableText(token ?? '-',
                style: const TextStyle(fontSize: 11, color: Colors.grey)),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text('Logout'),
              onTap: () {
                Navigator.pop(context);
                _logout();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Chat',
            onPressed: _openChats,
            icon: Badge(
              isLabelVisible: _chatUnread > 0,
              label: Text('$_chatUnread'),
              child: const Icon(Icons.chat),
            ),
          ),
          IconButton(
            tooltip: 'Info akun',
            onPressed: _showInfo,
            icon: const Icon(Icons.info_outline),
          ),
        ],
      ),
      body: FutureBuilder<UserProfile>(
        future: _profileFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off, size: 64, color: Colors.grey),
                    const SizedBox(height: 12),
                    Text(snapshot.error.toString(),
                        textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    ElevatedButton(
                        onPressed: _retry, child: const Text('Coba lagi')),
                  ],
                ),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: _loadSummary,
            child: _buildDashboard(snapshot.data!),
          );
        },
      ),
    );
  }

  Widget _buildDashboard(UserProfile p) {
    final photo = p.photoUrl ?? widget.user.photoURL;
    final firstName = p.displayName.split(' ').first;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        InkWell(
          onTap: () => _openProfile(p),
          child: Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: const Color(0xFF008069).withValues(alpha: 0.15),
                backgroundImage: photo != null ? NetworkImage(photo) : null,
                child: photo == null
                    ? Text(
                        p.displayName[0].toUpperCase(),
                        style: const TextStyle(
                          fontSize: 24,
                          color: Color(0xFF008069),
                          fontWeight: FontWeight.bold,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Halo, $firstName',
                      style: const TextStyle(
                          fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 2),
                    if (p.isComplete)
                      Text('${p.nim} • ${p.prodi}',
                          style: const TextStyle(color: Colors.grey))
                    else
                      const Text(
                        'Lengkapi profil Anda (NIM & prodi) →',
                        style: TextStyle(color: Colors.orange),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        DashboardCard(
          onTap: _openChats,
          child: ListTile(
            leading: const IconBubble(icon: Icons.chat),
            title: const Text('Chat',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            subtitle: Text(_chatUnread > 0
                ? '$_chatUnread pesan belum dibaca'
                : 'Kirim pesan ke teman & dosen'),
            trailing: const Icon(Icons.chevron_right),
          ),
        ),
        const SizedBox(height: 12),
        DashboardCard(
          onTap: _openRun,
          child: ListTile(
            leading: const IconBubble(
              icon: Icons.directions_run,
              color: Color(0xFFE8450F),
            ),
            title: const Text('Lari',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            subtitle: Text(
              _runTotals.totalRuns > 0
                  ? 'Total ${formatJarak(_runTotals.totalDistanceM)} km • '
                      '${_runTotals.totalRuns} kali lari'
                  : 'Lacak lari pakai GPS',
            ),
            trailing: IconButton(
              tooltip: 'Riwayat lari',
              icon: const Icon(Icons.history),
              onPressed: _openRunHistory,
            ),
          ),
        ),
        const SectionTitle('Statistik'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: StatCard(
                icon: Icons.bar_chart,
                color: const Color(0xFF008069),
                value: _chatUnread,
                label: 'Pesan belum dibaca',
                caption: '$_chatCount percakapan',
                onTap: _openChats,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                icon: Icons.insights,
                color: Colors.orange,
                value: _unread,
                label: 'Notifikasi baru',
                caption: '$_notifTotal notifikasi terakhir',
                onTap: _openInbox,
              ),
            ),
          ],
        ),
        const SectionTitle('Aktivitas Terbaru'),
        DashboardCard(
          child: _activities.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('Belum ada aktivitas',
                      style: TextStyle(color: Colors.grey)),
                )
              : Column(
                  children: [
                    for (final a in _activities)
                      ActivityTile(
                        isChat: a.isChat,
                        title: a.title,
                        subtitle: a.subtitle,
                        time: formatWaktuDaftar(a.time),
                        unread: a.unread,
                        onTap: () => _openActivity(a),
                      ),
                  ],
                ),
        ),
        const SectionTitle('Aksi Cepat'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: QuickAction(
                icon: Icons.edit_note,
                label: 'Ubah Profil',
                onTap: () => _openProfile(p),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: QuickAction(
                icon: Icons.inbox,
                label: 'Kotak Masuk',
                onTap: _openInbox,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: QuickAction(
                icon: Icons.add_comment,
                label: 'Chat Baru',
                onTap: _openContacts,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: QuickAction(
                icon: Icons.done_all,
                label: 'Tandai Dibaca',
                onTap: _markAllRead,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
