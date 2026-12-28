import 'package:flutter/material.dart';

/// Judul bagian di dashboard, contoh: "Statistik".
class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Text(
        text,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
      ),
    );
  }
}

/// Kartu putih membulat dengan bayangan tipis.
class DashboardCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  const DashboardCard({super.key, required this.child, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      elevation: 1,
      shadowColor: Colors.black12,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: child,
      ),
    );
  }
}

/// Ikon di dalam lingkaran pastel.
class IconBubble extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double radius;
  const IconBubble({
    super.key,
    required this.icon,
    this.color = const Color(0xFF008069),
    this.radius = 28,
  });

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: color.withValues(alpha: 0.12),
      child: Icon(icon, color: color),
    );
  }
}

/// Kartu statistik: ikon, angka besar, label, keterangan.
class StatCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final int value;
  final String label;
  final String caption;
  final VoidCallback? onTap;
  const StatCard({
    super.key,
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
    required this.caption,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return DashboardCard(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 12),
            Text(
              '$value',
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(caption, style: const TextStyle(color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}

/// Tombol kotak di "Aksi Cepat".
class QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const QuickAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return DashboardCard(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
        child: Column(
          children: [
            Icon(icon, color: const Color(0xFF008069), size: 28),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

/// Satu baris aktivitas terbaru.
class ActivityTile extends StatelessWidget {
  final bool isChat;
  final String title;
  final String subtitle;
  final String time;
  final bool unread;
  final VoidCallback? onTap;
  const ActivityTile({
    super.key,
    required this.isChat,
    required this.title,
    required this.subtitle,
    required this.time,
    required this.unread,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: IconBubble(
        icon: isChat ? Icons.chat : Icons.notifications,
        color: isChat ? const Color(0xFF008069) : Colors.orange,
        radius: 24,
      ),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontWeight: unread ? FontWeight.bold : FontWeight.normal),
      ),
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Text(time, style: const TextStyle(color: Colors.grey)),
      onTap: onTap,
    );
  }
}