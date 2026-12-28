import 'app_notification.dart';
import 'chat.dart';

/// Satu baris di "Aktivitas Terbaru" dashboard.
/// Isinya bisa dari chat terakhir atau notifikasi terbaru.
class RecentActivity {
  final bool isChat;
  final String title;
  final String subtitle;
  final DateTime time;
  final bool unread;
  final Conversation? conversation;
  final AppNotification? notification;

  const RecentActivity({
    required this.isChat,
    required this.title,
    required this.subtitle,
    required this.time,
    required this.unread,
    this.conversation,
    this.notification,
  });

  /// Gabungkan chat + notifikasi, urutkan dari yang paling baru, ambil 3.
  static List<RecentActivity> merge(
    List<Conversation> chats,
    List<AppNotification> notifications,
  ) {
    final items = <RecentActivity>[
      for (final c in chats)
        if (c.lastMessage != null)
          RecentActivity(
            isChat: true,
            title: c.title,
            subtitle: c.lastMessage!.isMine
                ? 'Anda: ${c.lastMessage!.body}'
                : c.lastMessage!.body,
            time: c.lastMessage!.createdAt,
            unread: c.unreadCount > 0,
            conversation: c,
          ),
      for (final n in notifications)
        RecentActivity(
          isChat: false,
          title: n.title,
          subtitle: n.body,
          time: n.createdAt,
          unread: !n.isRead,
          notification: n,
        ),
    ];
    items.sort((a, b) => b.time.compareTo(a.time));
    return items.take(3).toList();
  }
}