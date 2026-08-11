import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/arabic/arabic_digits.dart';
import '../../core/db/db_providers.dart';
import '../../core/settings/settings_providers.dart';

/// سبحة إلكترونية: عدّاد حر مع أهداف (٣٣ / ١٠٠ / بلا حد) وحلقة تقدّم.
class TasbihScreen extends ConsumerStatefulWidget {
  const TasbihScreen({super.key});

  @override
  ConsumerState<TasbihScreen> createState() => _TasbihScreenState();
}

class _TasbihScreenState extends ConsumerState<TasbihScreen> {
  static const _countKey = 'tasbih:count';
  static const _targetKey = 'tasbih:target';

  int _count = 0;

  /// null = بلا حد.
  int? _target = 33;
  bool _flash = false;
  Timer? _saveTimer;
  Timer? _flashTimer;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final db = ref.read(userDbProvider);
    final count = int.tryParse(await db.getState(_countKey) ?? '') ?? 0;
    final targetRaw = await db.getState(_targetKey);
    if (!mounted) return;
    setState(() {
      _count = count;
      _target = targetRaw == 'none' ? null : (int.tryParse(targetRaw ?? '') ?? 33);
    });
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _flashTimer?.cancel();
    // حفظ فوري عند الخروج (لا ينتظر المؤقت).
    ref.read(userDbProvider).setState(_countKey, '$_count');
    super.dispose();
  }

  void _persistCountDebounced() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 500), () {
      ref.read(userDbProvider).setState(_countKey, '$_count');
    });
  }

  void _tap() {
    setState(() => _count++);
    final vibrate = ref.read(tasbihVibrateProvider);
    final target = _target;
    if (target != null && _count % target == 0) {
      if (vibrate) HapticFeedback.heavyImpact();
      setState(() => _flash = true);
      _flashTimer?.cancel();
      _flashTimer = Timer(const Duration(milliseconds: 350), () {
        if (mounted) setState(() => _flash = false);
      });
    } else if (vibrate) {
      HapticFeedback.lightImpact();
    }
    _persistCountDebounced();
  }

  void _setTarget(int? target) {
    setState(() => _target = target);
    ref.read(userDbProvider).setState(_targetKey, target?.toString() ?? 'none');
  }

  Future<void> _confirmReset() async {
    final theme = ref.read(mushafThemeProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: theme.paper,
          title: Text('تصفير العدّاد',
              style: TextStyle(color: theme.uiText, fontSize: 18)),
          content: Text('هل تريد إعادة العدّاد إلى الصفر؟',
              style: TextStyle(color: theme.uiText)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('تصفير'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && mounted) {
      setState(() => _count = 0);
      ref.read(userDbProvider).setState(_countKey, '0');
      HapticFeedback.selectionClick();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(mushafThemeProvider);
    final vibrate = ref.watch(tasbihVibrateProvider);
    final target = _target;
    final round = target == null ? 0 : _count ~/ target + 1;
    final inRound = target == null ? 0 : _count % target;

    return Scaffold(
      backgroundColor: theme.paper,
      appBar: AppBar(
        backgroundColor: theme.chromeBar,
        foregroundColor: theme.chromeText,
        title: const Text('السبحة'),
        actions: [
          IconButton(
            icon: Icon(
              Icons.vibration,
              color: vibrate
                  ? theme.marker
                  : theme.chromeText.withValues(alpha: 0.4),
            ),
            tooltip: vibrate ? 'إيقاف الاهتزاز' : 'تفعيل الاهتزاز',
            onPressed: () =>
                ref.read(tasbihVibrateProvider.notifier).set(!vibrate),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'تصفير',
            onPressed: _confirmReset,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 33, label: Text('٣٣')),
                  ButtonSegment(value: 100, label: Text('١٠٠')),
                  ButtonSegment(value: 0, label: Text('بلا حد')),
                ],
                selected: {target ?? 0},
                onSelectionChanged: (s) =>
                    _setTarget(s.first == 0 ? null : s.first),
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: theme.marker.withValues(alpha: 0.15),
                  selectedForegroundColor: theme.marker,
                  foregroundColor: theme.uiText,
                ),
              ),
            ),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _tap,
                child: Center(
                  child: CustomPaint(
                    size: const Size(280, 280),
                    painter: _RingPainter(
                      progress: target == null
                          ? 0
                          : (inRound == 0 && _count > 0 ? 1 : inRound / target),
                      trackColor: theme.frame.withValues(alpha: 0.35),
                      progressColor:
                          _flash ? theme.highlight : theme.marker,
                    ),
                    child: SizedBox(
                      width: 280,
                      height: 280,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            toArabicDigits(_count),
                            style: TextStyle(
                              fontSize: 64,
                              fontWeight: FontWeight.bold,
                              color: theme.uiText,
                            ),
                          ),
                          if (target != null) ...[
                            Text(
                              'الجولة ${toArabicDigits(round)}',
                              style: TextStyle(
                                fontSize: 14,
                                color: theme.uiText.withValues(alpha: 0.6),
                              ),
                            ),
                            Text(
                              '${toArabicDigits(inRound)} من ${toArabicDigits(target)}',
                              style: TextStyle(
                                fontSize: 13,
                                color: theme.uiText.withValues(alpha: 0.5),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Text(
                'اضغط في أي مكان للعدّ',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 12, color: theme.uiText.withValues(alpha: 0.45)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
  });

  final double progress;
  final Color trackColor;
  final Color progressColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 8;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..color = trackColor;
    canvas.drawCircle(center, radius, track);

    if (progress > 0) {
      final arc = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round
        ..color = progressColor;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        // عكس اتجاه عقارب الساعة — يناسب الاتجاه العربي.
        -2 * math.pi * progress.clamp(0.0, 1.0),
        false,
        arc,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress ||
      old.trackColor != trackColor ||
      old.progressColor != progressColor;
}
