import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../core/db/models.dart';
import '../../../core/theme/mushaf_theme.dart';
import 'page_segments.dart';

/// نتيجة نقرة على كلمة: الكلمة ومستطيلها على الشاشة (لتموضع النافذة المنبثقة).
typedef WordTapCallback = void Function(PageWord word, Rect globalRect);
typedef AyahLongPressCallback = void Function(int ayahId, Offset globalPos);

/// مقطع نص قرآني متصل: Text.rich واحدة بلا عناصر لكل كلمة —
/// تحديد الكلمة المنقورة يتم عبر إحداثيات النص نفسها (أداء عالٍ).
class QuranTextRun extends StatefulWidget {
  const QuranTextRun({
    super.key,
    required this.words,
    required this.displayTexts,
    required this.fontSize,
    required this.theme,
    this.highlightedAyahId,
    this.markedAyahIds = const {},
    this.onWordTap,
    this.onAyahLongPress,
  });

  final List<PageWord> words;
  final List<String> displayTexts;
  final double fontSize;
  final MushafTheme theme;
  final int? highlightedAyahId;

  /// آيات عليها علامة/ملاحظة — يظهر لها مؤشر خفيف تحت رقم الآية.
  final Set<int> markedAyahIds;
  final WordTapCallback? onWordTap;
  final AyahLongPressCallback? onAyahLongPress;

  @override
  State<QuranTextRun> createState() => _QuranTextRunState();
}

class _QuranTextRunState extends State<QuranTextRun> {
  final _textKey = GlobalKey();

  /// بداية ونهاية كل كلمة داخل النص المبني (بوحدة UTF-16).
  final List<int> _starts = [];
  final List<int> _ends = [];
  List<Rect> _highlightRects = const [];

  RenderParagraph? get _paragraph =>
      _textKey.currentContext?.findRenderObject() as RenderParagraph?;

  TextSpan _buildSpan() {
    _starts.clear();
    _ends.clear();
    final children = <InlineSpan>[];
    final buffer = StringBuffer();
    for (var i = 0; i < widget.words.length; i++) {
      final word = widget.words[i];
      final text = widget.displayTexts[i];
      _starts.add(buffer.length);
      buffer.write(text);
      _ends.add(buffer.length);
      final isMarked =
          word.isAyahMarker && widget.markedAyahIds.contains(word.ayahId);
      children.add(TextSpan(
        text: '$text ',
        style: word.isAyahMarker
            ? TextStyle(
                color: widget.theme.marker,
                fontSize: widget.fontSize * 0.92,
                decoration: isMarked ? TextDecoration.underline : null,
                decorationColor: widget.theme.marker,
              )
            : null,
      ));
      buffer.write(' ');
    }
    return TextSpan(
      style: TextStyle(
        fontFamily: kHafsFont,
        fontSize: widget.fontSize,
        height: 2.0,
        color: widget.theme.quranText,
      ),
      children: children,
    );
  }

  int? _wordIndexAt(Offset localPosition) {
    final paragraph = _paragraph;
    if (paragraph == null) return null;
    final position = paragraph.getPositionForOffset(localPosition);
    final offset = position.offset;
    // بحث ثنائي عن الكلمة التي تحوي هذا الموضع.
    var lo = 0, hi = _starts.length - 1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (offset < _starts[mid]) {
        hi = mid - 1;
      } else if (offset > _ends[mid]) {
        lo = mid + 1;
      } else {
        return mid;
      }
    }
    return null;
  }

  Rect? _wordRect(int index) {
    final paragraph = _paragraph;
    if (paragraph == null) return null;
    final boxes = paragraph.getBoxesForSelection(TextSelection(
      baseOffset: _starts[index],
      extentOffset: _ends[index],
    ));
    if (boxes.isEmpty) return null;
    var rect = boxes.first.toRect();
    for (final b in boxes.skip(1)) {
      rect = rect.expandToInclude(b.toRect());
    }
    final topLeft = paragraph.localToGlobal(rect.topLeft);
    return topLeft & rect.size;
  }

  void _handleTapUp(TapUpDetails details) {
    final index = _wordIndexAt(details.localPosition);
    if (index == null) return;
    final word = widget.words[index];
    final rect = _wordRect(index) ??
        (details.globalPosition & const Size(1, 1));
    widget.onWordTap?.call(word, rect);
  }

  void _handleLongPress(LongPressStartDetails details) {
    final index = _wordIndexAt(details.localPosition);
    if (index == null) return;
    widget.onAyahLongPress
        ?.call(widget.words[index].ayahId, details.globalPosition);
  }

  void _computeHighlight() {
    final target = widget.highlightedAyahId;
    final paragraph = _paragraph;
    if (target == null || paragraph == null) {
      if (_highlightRects.isNotEmpty) {
        setState(() => _highlightRects = const []);
      }
      return;
    }
    int? first, last;
    for (var i = 0; i < widget.words.length; i++) {
      if (widget.words[i].ayahId == target) {
        first ??= i;
        last = i;
      }
    }
    if (first == null) {
      if (_highlightRects.isNotEmpty) {
        setState(() => _highlightRects = const []);
      }
      return;
    }
    final boxes = paragraph.getBoxesForSelection(TextSelection(
      baseOffset: _starts[first],
      extentOffset: _ends[last!],
    ));
    final rects = [for (final b in boxes) b.toRect().inflate(2)];
    setState(() => _highlightRects = rects);
  }

  @override
  void didUpdateWidget(QuranTextRun old) {
    super.didUpdateWidget(old);
    if (old.highlightedAyahId != widget.highlightedAyahId ||
        old.fontSize != widget.fontSize) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _computeHighlight();
      });
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.highlightedAyahId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _computeHighlight();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: widget.onWordTap == null ? null : _handleTapUp,
      onLongPressStart:
          widget.onAyahLongPress == null ? null : _handleLongPress,
      child: Stack(
        children: [
          if (_highlightRects.isNotEmpty)
            Positioned.fill(
              child: CustomPaint(
                painter: _HighlightPainter(
                  rects: _highlightRects,
                  color: widget.theme.highlight,
                ),
              ),
            ),
          Text.rich(
            _buildSpan(),
            key: _textKey,
            textAlign: TextAlign.justify,
            textDirection: TextDirection.rtl,
          ),
        ],
      ),
    );
  }
}

class _HighlightPainter extends CustomPainter {
  const _HighlightPainter({required this.rects, required this.color});

  final List<Rect> rects;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (final rect in rects) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(6)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_HighlightPainter old) =>
      old.rects != rects || old.color != color;
}
