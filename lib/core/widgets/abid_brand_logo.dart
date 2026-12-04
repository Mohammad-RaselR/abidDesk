import 'package:flutter/material.dart';

/// Crisp geometric AbidDesk emblem representing packaged Android builds.
class AbidBrandLogo extends StatelessWidget {
  const AbidBrandLogo({super.key, this.size = 32});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _AbidLogoPainter()),
    );
  }
}

class _AbidLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, w, h),
      Radius.circular(w * 0.24),
    );

    // Deep Navy solid base
    final bgPaint = Paint()..color = const Color(0xFF0F2744);
    canvas.drawRRect(rrect, bgPaint);

    // Subtle crisp inner frame
    final borderPaint = Paint()
      ..color = const Color(0xFF2B6CB0).withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.04;
    canvas.drawRRect(rrect.deflate(w * 0.04), borderPaint);

    // Stylized 'A' / Store Package frame in Electric Blue & Teal
    final stroke = Paint()
      ..color = const Color(0xFF5B9BFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final aPath = Path()
      ..moveTo(w * 0.26, h * 0.74)
      ..lineTo(w * 0.5, h * 0.23)
      ..lineTo(w * 0.74, h * 0.74);
    canvas.drawPath(aPath, stroke);

    // Teal accent crossbar / download indicator
    final accentPaint = Paint()
      ..color = const Color(0xFF2DD4BF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.095
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(w * 0.36, h * 0.58),
      Offset(w * 0.64, h * 0.58),
      accentPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

