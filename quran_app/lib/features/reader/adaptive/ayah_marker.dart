import 'dart:math' as math;

import 'package:flutter/material.dart';

/// موضع حلقة شارة آية داخل مقطع النص.
@immutable
class AyahRing {
  const AyahRing({
    required this.center,
    required this.radius,
    this.marked = false,
  });

  final Offset center;
  final double radius;

  /// آية عليها علامة/ملاحظة — تُملأ الشارة بلون خفيف.
  final bool marked;

  @override
  bool operator ==(Object other) =>
      other is AyahRing &&
      other.center == center &&
      other.radius == radius &&
      other.marked == marked;

  @override
  int get hashCode => Object.hash(center, radius, marked);
}

/// يرسم خلف النص: تظليل الآية المختارة وحلقات أرقام الآيات المزخرفة
/// على نمط علامات المصحف المطبوع.
class AyahDecorationsPainter extends CustomPainter {
  const AyahDecorationsPainter({
    required this.highlightRects,
    required this.highlightColor,
    required this.rings,
    required this.ringColor,
  });

  final List<Rect> highlightRects;
  final Color highlightColor;
  final List<AyahRing> rings;
  final Color ringColor;

  @override
  void paint(Canvas canvas, Size size) {
    final highlightPaint = Paint()..color = highlightColor;
    for (final rect in highlightRects) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(6)),
        highlightPaint,
      );
    }
    for (final ring in rings) {
      paintAyahOrnament(
          canvas, ring.center, ring.radius, ringColor, ring.marked);
    }
  }

  @override
  bool shouldRepaint(AyahDecorationsPainter old) =>
      !identical(old.highlightRects, highlightRects) ||
      !identical(old.rings, rings) ||
      old.highlightColor != highlightColor ||
      old.ringColor != ringColor;
}

/// زخرفة رأس الآية: دائرة بإكليل فصوص ونقاط، والرقم يُعرض نصًا فوقها.
void paintAyahOrnament(
  Canvas canvas,
  Offset center,
  double r,
  Color color,
  bool marked,
) {
  final stroke = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(1.0, r * 0.08);

  if (marked) {
    canvas.drawCircle(
        center, r * 0.86, Paint()..color = color.withValues(alpha: 0.15));
  }

  canvas.drawCircle(center, r * 0.70, stroke);

  const petals = 8;
  final petalPaint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(0.8, r * 0.06);
  for (var i = 0; i < petals; i++) {
    final angle = i * 2 * math.pi / petals + math.pi / petals;
    final c = center + Offset.fromDirection(angle, r * 0.84);
    canvas.drawCircle(c, r * 0.13, petalPaint);
  }
  final dotPaint = Paint()..color = color;
  for (var i = 0; i < petals; i++) {
    final angle = i * 2 * math.pi / petals;
    final c = center + Offset.fromDirection(angle, r * 0.90);
    canvas.drawCircle(c, r * 0.05, dotPaint);
  }
}
