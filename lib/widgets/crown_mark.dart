import 'package:flutter/material.dart';

class CrownMark extends StatelessWidget {
  final double size;
  final Color color;

  const CrownMark({
    super.key,
    this.size = 26,
    this.color = const Color(0xFFFFC857),
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size * 1.25, size),
      painter: _CrownPainter(color),
    );
  }
}

class _CrownPainter extends CustomPainter {
  final Color color;

  const _CrownPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.08, size.height * 0.30)
      ..lineTo(size.width * 0.29, size.height * 0.52)
      ..lineTo(size.width * 0.43, size.height * 0.12)
      ..lineTo(size.width * 0.62, size.height * 0.50)
      ..lineTo(size.width * 0.88, size.height * 0.22)
      ..lineTo(size.width * 0.82, size.height * 0.82)
      ..quadraticBezierTo(
        size.width * 0.50,
        size.height * 0.94,
        size.width * 0.16,
        size.height * 0.82,
      )
      ..close();

    final paint = Paint()
      ..shader = LinearGradient(
        colors: [color.withValues(alpha: 0.78), color, const Color(0xFFFFE6A3)],
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
      ).createShader(Offset.zero & size)
      ..style = PaintingStyle.fill;

    canvas.drawPath(path, paint);

    final outline = Paint()
      ..color = const Color(0xFF9B6414).withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.025;
    canvas.drawPath(path, outline);

    final gemPaint = Paint()..color = const Color(0xFF8C4B12);
    for (final point in [
      Offset(size.width * 0.29, size.height * 0.52),
      Offset(size.width * 0.43, size.height * 0.12),
      Offset(size.width * 0.62, size.height * 0.50),
      Offset(size.width * 0.88, size.height * 0.22),
    ]) {
      canvas.drawCircle(point, size.width * 0.035, gemPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CrownPainter oldDelegate) =>
      oldDelegate.color != color;
}
