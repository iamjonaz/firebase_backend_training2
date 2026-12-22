import 'package:flutter/material.dart';
import 'package:firebase_backend_training/models/chat.dart';
import 'package:firebase_backend_training/utils/chat_format.dart';

/// [Materi 10] Widget kecil yang dipakai beberapa halaman chat.

/// Warna khas WhatsApp
class ChatColors {
  ChatColors._();
  static const primary = Color(0xFF075E54);
  static const accent = Color(0xFF25D366);
  static const background = Color(0xFFECE5DD);
  static const myBubble = Color(0xFFDCF8C6);
  static const readTick = Color(0xFF34B7F1);
}

/// Avatar bulat berisi huruf pertama nama, warnanya tetap per user.
class ChatAvatar extends StatelessWidget {
  final String name;
  final int seed;
  final double radius;

  const ChatAvatar({super.key, required this.name, required this.seed, this.radius = 24});

  static const _colors = [
    Colors.teal, Colors.indigo, Colors.orange, Colors.purple,
    Colors.blueGrey, Colors.pink, Colors.green, Colors.brown,
  ];

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: _colors[seed % _colors.length],
      child: Text(
        name.isEmpty ? '?' : name[0].toUpperCase(),
        style: TextStyle(color: Colors.white, fontSize: radius * 0.8),
      ),
    );
  }
}

/// Ikon centang sesuai status pesan.
class StatusTick extends StatelessWidget {
  final MessageStatus status;
  final double size;

  const StatusTick({super.key, required this.status, this.size = 16});

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      MessageStatus.sending => Icon(Icons.access_time, size: size - 2, color: Colors.grey),
      MessageStatus.failed => Icon(Icons.error_outline, size: size, color: Colors.red),
      MessageStatus.sent => Icon(Icons.done, size: size, color: Colors.grey),
      MessageStatus.delivered => Icon(Icons.done_all, size: size, color: Colors.grey),
      MessageStatus.read => Icon(Icons.done_all, size: size, color: ChatColors.readTick),
    };
  }
}

/// Gelembung satu pesan. Pesan kita di kanan (hijau), pesan lawan di kiri (putih).
class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final MessageStatus? status;
  final VoidCallback? onRetry;

  const MessageBubble({super.key, required this.message, this.status, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final mine = message.isMine;
    final bubble = Container(
      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
      margin: EdgeInsets.only(
        top: 2,
        bottom: 2,
        left: mine ? 48 : 8,
        right: mine ? 8 : 48,
      ),
      padding: const EdgeInsets.fromLTRB(10, 6, 8, 4),
      decoration: BoxDecoration(
        color: mine ? ChatColors.myBubble : Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(10),
          topRight: const Radius.circular(10),
          bottomLeft: Radius.circular(mine ? 10 : 0),
          bottomRight: Radius.circular(mine ? 0 : 10),
        ),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 1, offset: Offset(0, 1))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(message.body, style: const TextStyle(fontSize: 15.5)),
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(formatJam(message.createdAt),
                  style: const TextStyle(fontSize: 11, color: Colors.black54)),
              if (mine && status != null) ...[
                const SizedBox(width: 3),
                StatusTick(status: status!),
              ],
            ],
          ),
          if (status == MessageStatus.failed)
            const Text('Gagal terkirim. Ketuk untuk kirim ulang.',
                style: TextStyle(fontSize: 11, color: Colors.red)),
        ],
      ),
    );

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: status == MessageStatus.failed
          ? GestureDetector(onTap: onRetry, child: bubble)
          : bubble,
    );
  }
}

/// Label tanggal di tengah ("Hari ini", "Kemarin", ...).
class DateChip extends StatelessWidget {
  final DateTime date;

  const DateChip({super.key, required this.date});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFE1F2FB),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(formatLabelTanggal(date),
            style: const TextStyle(fontSize: 12, color: Colors.black87)),
      ),
    );
  }
}