import 'package:flutter/material.dart';

import '../../../core/db/models.dart';
import '../../../core/theme/mushaf_theme.dart';
import 'page_segments.dart';

/// إطار اسم السورة المزخرف + البسملة، بأسلوب المصحف التقليدي.
class SurahHeaderFrame extends StatelessWidget {
  const SurahHeaderFrame({
    super.key,
    required this.surah,
    required this.withBasmala,
    required this.theme,
    required this.fontSize,
  });

  final Surah surah;
  final bool withBasmala;
  final MushafTheme theme;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          height: fontSize * 2.4,
          decoration: BoxDecoration(
            color: theme.frameFill,
            border: Border.symmetric(
              horizontal: BorderSide(color: theme.frame, width: 1.4),
            ),
          ),
          child: CustomPaint(
            painter: _FrameOrnamentPainter(color: theme.frame),
            child: Center(
              child: Text(
                'سُورَةُ ${surah.nameAr}',
                style: TextStyle(
                  fontFamily: kHafsFont,
                  fontSize: fontSize * 1.05,
                  color: theme.uiText,
                  height: 1.2,
                ),
                textDirection: TextDirection.rtl,
              ),
            ),
          ),
        ),
        if (withBasmala)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Text(
              kBasmala,
              style: TextStyle(
                fontFamily: kHafsFont,
                fontSize: fontSize * 0.95,
                color: theme.uiText,
                height: 1.6,
              ),
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }
}

/// زخرفتان جانبيتان في إطار اسم السورة تحاكيان مدالية المصحف.
class _FrameOrnamentPainter extends CustomPainter {
  const _FrameOrnamentPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final fill = Paint()
      ..color = color.withValues(alpha: 0.15)
      ..style = PaintingStyle.fill;

    for (final cx in [size.height * 0.75, size.width - size.height * 0.75]) {
      final center = Offset(cx, size.height / 2);
      final r = size.height * 0.30;
      final path = Path();
      // مدالية ثمانية الفصوص.
      for (var i = 0; i < 8; i++) {
        final angle = i * 3.14159 / 4;
        final lobe = Rect.fromCircle(
          center: center + Offset.fromDirection(angle, r * 0.72),
          radius: r * 0.34,
        );
        path.addOval(lobe);
      }
      path.addOval(Rect.fromCircle(center: center, radius: r * 0.62));
      canvas.drawPath(path, fill);
      canvas.drawPath(path, stroke);
      canvas.drawCircle(center, r * 0.40, stroke);
    }
  }

  @override
  bool shouldRepaint(_FrameOrnamentPainter old) => old.color != color;
}
