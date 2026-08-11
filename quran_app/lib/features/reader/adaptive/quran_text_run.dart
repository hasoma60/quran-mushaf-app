import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../core/db/models.dart';
import '../../../core/theme/mushaf_theme.dart';
import 'ayah_marker.dart';
import 'page_segments.dart';

/// نتيجة نقرة على كلمة: الكلمة ومستطيلها على الشاشة (لتموضع النافذة المنبثقة).
typedef WordTapCallback = void Function(PageWord word, Rect globalRect);
typedef AyahLongPressCallback = void Function(int ayahId, Offset globalPos);

/// مقطع نص قرآني متصل: Text.rich واحدة بلا عناصر لكل كلمة —
/// تحديد الكلمة المنقورة يتم عبر إحداثيات النص نفسها (أداء عالٍ).
///
/// شارات أرقام الآيات تُرسم خلف أرقامها النصية (لا WidgetSpan —
/// ترتيب العناصر المضمنة في النص RTL غير موثوق في المحرك).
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
    this.fontFamily = kHafsFont,
    this.separator = ' ',
    this.textAlign = TextAlign.justify,
    this.lineHeight = 2.0,
    this.markerScale = 0.92,
    this.textColor,
    this.useDrawnMarkers = true,
    this.glossedWordIds = const {},
    this.fontFamilies,
  });

  final List<PageWord> words;
  final List<String> displayTexts;

  /// خط كل كلمة على حدة (خطوط صفحات المصحف المطبوعة) —
  /// null للكلمة يعني وراثة [fontFamily] العام.
  final List<String?>? fontFamilies;
  final double fontSize;
  final MushafTheme theme;
  final int? highlightedAyahId;

  /// آيات عليها علامة/ملاحظة — تُملأ شارتها بلون خفيف.
  final Set<int> markedAyahIds;
  final WordTapCallback? onWordTap;
  final AyahLongPressCallback? onAyahLongPress;

  /// تخصيصات وضع المصحف (خط الصفحة، بلا فواصل، سطر واحد).
  final String fontFamily;
  final String separator;
  final TextAlign textAlign;
  final double lineHeight;
  final double markerScale;
  final Color? textColor;

  /// رسم شارة رقم الآية يدويًا (وضع القراءة المتكيفة) —
  /// خطوط صفحات المصحف V2 تحوي العلامة كحرف جاهز فلا تحتاجها.
  final bool useDrawnMarkers;

  /// كلمات لها شرح — تُلوَّن بلون مميز ليعرف القارئ أن لها معنى.
  final Set<int> glossedWordIds;

  @override
  State<QuranTextRun> createState() => _QuranTextRunState();
}

class _QuranTextRunState extends State<QuranTextRun> {
  final _textKey = GlobalKey();

  /// بداية ونهاية كل كلمة داخل النص المبني (بوحدة UTF-16).
  final List<int> _starts = [];
  final List<int> _ends = [];
  List<Rect> _highlightRects = const [];
  List<AyahRing> _rings = const [];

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
      final family = widget.fontFamilies?[i];
      final isMarked =
          word.isAyahMarker && widget.markedAyahIds.contains(word.ayahId);
      if (word.isAyahMarker && widget.useDrawnMarkers && family == null) {
        // أرقام نصية صغيرة والحلقة المزخرفة تُرسم خلفها.
        final digitScale =
            text.length >= 3 ? 0.52 : (text.length == 2 ? 0.64 : 0.76);
        final padded = '   $text   ';
        _starts.add(buffer.length);
        buffer.write(padded);
        _ends.add(buffer.length);
        children.add(TextSpan(
          text: '$padded${widget.separator}',
          style: TextStyle(
            color: widget.theme.marker,
            fontSize: widget.fontSize * digitScale,
            fontWeight: FontWeight.w700,
            fontFamily: null,
          ),
        ));
        buffer.write(widget.separator);
        continue;
      }
      _starts.add(buffer.length);
      buffer.write(text);
      _ends.add(buffer.length);
      final isGlossed =
          !word.isAyahMarker && widget.glossedWordIds.contains(word.id);
      children.add(TextSpan(
        text: text,
        style: word.isAyahMarker
            ? TextStyle(
                color: widget.theme.marker,
                fontSize: widget.fontSize * widget.markerScale,
                fontFamily: family,
                decoration: isMarked ? TextDecoration.underline : null,
                decorationColor: widget.theme.marker,
              )
            : (isGlossed
                ? TextStyle(
                    color: widget.theme.glossedText, fontFamily: family)
                : (family == null
                    ? null
                    : TextStyle(fontFamily: family))),
      ));
      // الفاصل بنمط المقطع العام — خطوط الصفحات قد لا تحوي حرف المسافة.
      if (widget.separator.isNotEmpty) {
        children.add(TextSpan(text: widget.separator));
      }
      buffer.write(widget.separator);
    }
    return TextSpan(
      style: TextStyle(
        fontFamily: widget.fontFamily,
        fontSize: widget.fontSize,
        height: widget.lineHeight,
        color: widget.textColor ?? widget.theme.quranText,
      ),
      children: children,
    );
  }

  int? _wordIndexAt(Offset localPosition) {
    final paragraph = _paragraph;
    if (paragraph == null || _starts.isEmpty) return null;
    final position = paragraph.getPositionForOffset(localPosition);
    final offset = position.offset;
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
    // النقرة وقعت في فاصل بين كلمتين — نلتقط الأقرب.
    final after = lo.clamp(0, _starts.length - 1);
    final before = (lo - 1).clamp(0, _starts.length - 1);
    final distAfter = (_starts[after] - offset).abs();
    final distBefore = (offset - _ends[before]).abs();
    return distBefore <= distAfter ? before : after;
  }

  Rect? _wordRectLocal(int index) {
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
    return rect;
  }

  Rect? _wordRectGlobal(int index) {
    final paragraph = _paragraph;
    final rect = _wordRectLocal(index);
    if (paragraph == null || rect == null) return null;
    return paragraph.localToGlobal(rect.topLeft) & rect.size;
  }

  void _handleTapUp(TapUpDetails details) {
    final index = _wordIndexAt(details.localPosition);
    if (index == null) return;
    final word = widget.words[index];
    final rect = _wordRectGlobal(index) ??
        (details.globalPosition & const Size(1, 1));
    widget.onWordTap?.call(word, rect);
  }

  void _handleLongPress(LongPressStartDetails details) {
    final index = _wordIndexAt(details.localPosition);
    if (index == null) return;
    widget.onAyahLongPress
        ?.call(widget.words[index].ayahId, details.globalPosition);
  }

  /// يحسب مواضع الحلقات والتظليل بعد اكتمال التخطيط.
  void _computeDecorations() {
    if (!mounted || _paragraph == null) return;

    final rings = <AyahRing>[];
    if (widget.useDrawnMarkers) {
      for (var i = 0; i < widget.words.length; i++) {
        final word = widget.words[i];
        if (!word.isAyahMarker) continue;
        final rect = _wordRectLocal(i);
        if (rect == null) continue;
        rings.add(AyahRing(
          center: rect.center,
          radius: widget.fontSize * 0.62,
          marked: widget.markedAyahIds.contains(word.ayahId),
        ));
      }
    }

    var highlights = const <Rect>[];
    final target = widget.highlightedAyahId;
    if (target != null) {
      int? first, last;
      for (var i = 0; i < widget.words.length; i++) {
        if (widget.words[i].ayahId == target) {
          first ??= i;
          last = i;
        }
      }
      if (first != null) {
        final boxes = _paragraph!.getBoxesForSelection(TextSelection(
          baseOffset: _starts[first],
          extentOffset: _ends[last!],
        ));
        highlights = [for (final b in boxes) b.toRect().inflate(2)];
      }
    }

    if (!listEquals(rings, _rings) || !listEquals(highlights, _highlightRects)) {
      setState(() {
        _rings = rings;
        _highlightRects = highlights;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _computeDecorations());
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: widget.onWordTap == null ? null : _handleTapUp,
      onLongPressStart:
          widget.onAyahLongPress == null ? null : _handleLongPress,
      child: Stack(
        children: [
          if (_highlightRects.isNotEmpty || _rings.isNotEmpty)
            Positioned.fill(
              child: CustomPaint(
                painter: AyahDecorationsPainter(
                  highlightRects: _highlightRects,
                  highlightColor: widget.theme.highlight,
                  rings: _rings,
                  ringColor: widget.theme.marker,
                ),
              ),
            ),
          Text.rich(
            _buildSpan(),
            key: _textKey,
            textAlign: widget.textAlign,
            textDirection: TextDirection.rtl,
          ),
        ],
      ),
    );
  }
}
