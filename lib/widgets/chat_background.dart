import 'package:flutter/material.dart';

/// Latar ruang chat ala WhatsApp: krem dengan coretan doodle tipis.
class ChatBackground extends StatelessWidget {
  final Widget child;
  const ChatBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFEFEAE2),
      child: CustomPaint(
        painter: _DoodlePainter(),
        child: child,
      ),
    );
  }
}

class _DoodlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF008069).withValues(alpha: 0.06)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    const step = 92.0;
    var row = 0;
    for (double y = 24; y < size.height; y += step, row++) {
      for (double x = 24 + (row.isOdd ? step / 2 : 0);
          x < size.width;
          x += step) {
        canvas.drawCircle(Offset(x, y), 11, paint);
        canvas.save();
        canvas.translate(x + 34, y + 30);
        canvas.rotate(0.5);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-10, -13, 20, 26),
            const Radius.circular(3),
          ),
          paint,
        );
        canvas.restore();
        final path = Path()
          ..moveTo(x - 14, y + 42)
          ..quadraticBezierTo(x - 4, y + 34, x + 6, y + 42)
          ..quadraticBezierTo(x + 16, y + 50, x + 26, y + 42);
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}