/// [Materi 10] Model untuk fitur chat.
///
/// Status pesan milik kita (seperti WhatsApp):
///   sending   🕓  sedang dikirim (belum sampai server)
///   failed    ⚠️  gagal dikirim (ketuk untuk kirim ulang)
///   sent      ✓   tersimpan di server
///   delivered ✓✓  sudah sampai di HP penerima
///   read      ✓✓ (biru) sudah dibaca penerima
enum MessageStatus { sending, failed, sent, delivered, read }

/// User yang bisa diajak chat (dari GET /api/me/contacts).
class ChatUser {
  final int id;
  final String? name;
  final String email;
  final String? nim;
  final String? prodi;
  final String role;
  final String? photoUrl;
  final String? phone;
  final DateTime? lastSeenAt;

  const ChatUser({
    required this.id,
    this.name,
    required this.email,
    this.nim,
    this.prodi,
    this.role = 'mahasiswa',
    this.photoUrl,
    this.phone,
    this.lastSeenAt,
  });

  factory ChatUser.fromJson(Map<String, dynamic> json) => ChatUser(
        id: json['id'] as int,
        name: json['name'] as String?,
        email: json['email'] as String,
        nim: json['nim'] as String?,
        prodi: json['prodi'] as String?,
        role: json['role'] as String? ?? 'mahasiswa',
        photoUrl: json['photo_url'] as String?,
        phone: json['phone'] as String?,
        lastSeenAt: json['last_seen_at'] == null
            ? null
            : DateTime.tryParse(json['last_seen_at'] as String),
      );

  String get displayName => name ?? email;
}

/// Satu pesan.
class ChatMessage {
  final int? id;
  final int conversationId;
  final int senderId;
  final String? senderName;
  final String body;
  final String? clientId;
  final DateTime createdAt;
  final bool isMine;
  final MessageStatus? localStatus;

  const ChatMessage({
    this.id,
    required this.conversationId,
    required this.senderId,
    this.senderName,
    required this.body,
    this.clientId,
    required this.createdAt,
    required this.isMine,
    this.localStatus,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id'] as int,
        conversationId: json['conversation_id'] as int,
        senderId: json['sender_id'] as int,
        senderName: json['sender_name'] as String?,
        body: json['body'] as String,
        clientId: json['client_id'] as String?,
        createdAt: DateTime.parse(json['created_at'] as String),
        isMine: json['is_mine'] as bool? ?? false,
      );

  factory ChatMessage.pending({
    required int conversationId,
    required String body,
    required String clientId,
  }) =>
      ChatMessage(
        conversationId: conversationId,
        senderId: 0,
        body: body,
        clientId: clientId,
        createdAt: DateTime.now(),
        isMine: true,
        localStatus: MessageStatus.sending,
      );

  ChatMessage copyWith({MessageStatus? localStatus}) => ChatMessage(
        id: id,
        conversationId: conversationId,
        senderId: senderId,
        senderName: senderName,
        body: body,
        clientId: clientId,
        createdAt: createdAt,
        isMine: isMine,
        localStatus: localStatus,
      );

  MessageStatus statusWith({required int deliveredUpTo, required int readUpTo}) {
    if (localStatus != null) return localStatus!;
    if (id == null) return MessageStatus.sending;
    if (readUpTo >= id!) return MessageStatus.read;
    if (deliveredUpTo >= id!) return MessageStatus.delivered;
    return MessageStatus.sent;
  }
}

/// Satu percakapan di daftar chat (GET /api/me/chats).
class Conversation {
  final int id;
  final String type;
  final String title;
  final ChatUser? peer;
  final ChatMessage? lastMessage;
  final int unreadCount;
  final int deliveredUpTo;
  final int readUpTo;

  const Conversation({
    required this.id,
    required this.type,
    required this.title,
    this.peer,
    this.lastMessage,
    this.unreadCount = 0,
    this.deliveredUpTo = 0,
    this.readUpTo = 0,
  });

  factory Conversation.fromJson(Map<String, dynamic> json) => Conversation(
        id: json['id'] as int,
        type: json['type'] as String? ?? 'private',
        title: json['title'] as String? ?? 'Chat',
        peer: json['peer'] == null
            ? null
            : ChatUser.fromJson(json['peer'] as Map<String, dynamic>),
        lastMessage: json['last_message'] == null
            ? null
            : ChatMessage.fromJson(json['last_message'] as Map<String, dynamic>),
        unreadCount: json['unread_count'] as int? ?? 0,
        deliveredUpTo: json['delivered_up_to'] as int? ?? 0,
        readUpTo: json['read_up_to'] as int? ?? 0,
      );

  MessageStatus? get lastMessageStatus => lastMessage?.isMine == true
      ? lastMessage!.statusWith(deliveredUpTo: deliveredUpTo, readUpTo: readUpTo)
      : null;
}

/// Hasil GET /api/me/chats
class ChatList {
  final List<Conversation> items;
  final int totalUnread;

  const ChatList({required this.items, required this.totalUnread});
}

/// Hasil GET /api/me/chats/{id}/messages
class MessagePage {
  final List<ChatMessage> messages;
  final int deliveredUpTo;
  final int readUpTo;
  final bool hasMore;

  const MessagePage({
    required this.messages,
    required this.deliveredUpTo,
    required this.readUpTo,
    required this.hasMore,
  });
}