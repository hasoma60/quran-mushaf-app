import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/arabic/arabic_digits.dart';
import '../../../core/db/db_providers.dart';
import '../../../core/db/models.dart';
import '../../../core/settings/settings_providers.dart';
import '../../../core/theme/mushaf_theme.dart';
import '../adaptive/adaptive_page.dart';
import '../adaptive/page_segments.dart';
import '../adaptive/quran_text_run.dart';
import '../adaptive/surah_header_frame.dart';
import '../page_chrome_bar.dart';
import '../reader_providers.dart';
import 'page_font_loader.dart';

/// صفحة المصحف المطابقة (١٥ سطرًا) بخطوط مجمع الملك فهد لكل صفحة.
class MushafPage extends ConsumerWidget {
  const MushafPage({
    super.key,
    required this.page,
    this.onWordTap,
    this.onAyahLongPress,
    this.onChromeAction,
  });

  final int page;
  final WordTapCallback? onWordTap;
  final AyahLongPressCallback? onAyahLongPress;
  final ValueChanged<ChromeAction>? onChromeAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(mushafThemeProvider);
    final dataAsync = ref.watch(pageDataProvider(page));
    final highlightedAyah = ref.watch(highlightedAyahProvider);
    final marked = ref.watch(markedAyahIdsProvider).value ?? const <int>{};
    final showGlossed = ref.watch(highlightGlossedProvider);

    return RepaintBoundary(
      child: ColoredBox(
        color: theme.paper,
        child: dataAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Text('تعذر تحميل الصفحة\n$e',
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.uiText)),
          ),
          data: (data) => FutureBuilder<bool>(
            future: PageFontLoader.instance.ensureLoaded(page),
            builder: (context, fontSnapshot) {
              if (!fontSnapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              PageFontLoader.instance.prefetch(page);
              if (fontSnapshot.data == false) {
                return _FontMissing(theme: theme);
              }
              return _MushafBody(
                data: data,
                theme: theme,
                highlightedAyah: highlightedAyah?.page == page
                    ? highlightedAyah?.ayahId
                    : null,
                markedAyahIds: marked,
                glossedWordIds: showGlossed ? data.glossedWordIds : const {},
                onWordTap: onWordTap,
                onAyahLongPress: onAyahLongPress,
                onChromeAction: onChromeAction,
              );
            },
          ),
        ),
      ),
    );
  }
}

class _FontMissing extends StatelessWidget {
  const _FontMissing({required this.theme});

  final MushafTheme theme;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'خطوط المصحف غير متوفرة\nيلزم تنزيل حزمة خطوط صفحات المصحف '
          'لعرض الوضع المطابق للمطبوع',
          textAlign: TextAlign.center,
          style: TextStyle(color: theme.uiText, fontSize: 16, height: 1.8),
        ),
      ),
    );
  }
}

class _MushafBody extends StatelessWidget {
  const _MushafBody({
    required this.data,
    required this.theme,
    required this.highlightedAyah,
    required this.markedAyahIds,
    this.glossedWordIds = const {},
    this.onWordTap,
    this.onAyahLongPress,
    this.onChromeAction,
  });

  final QuranPageData data;
  final MushafTheme theme;
  final int? highlightedAyah;
  final Set<int> markedAyahIds;
  final Set<int> glossedWordIds;
  final WordTapCallback? onWordTap;
  final AyahLongPressCallback? onAyahLongPress;
  final ValueChanged<ChromeAction>? onChromeAction;

  @override
  Widget build(BuildContext context) {
    // كلمات صفحة طبعة V2 فقط، مجمعة حسب السطر.
    final wordsByLine = <int, List<PageWord>>{};
    for (final w in data.words) {
      final line = w.line15;
      if (w.v2page == data.page && line != null) {
        wordsByLine.putIfAbsent(line, () => []).add(w);
      }
    }
    final lines = [...data.lines]..sort((a, b) => a.line.compareTo(b.line));
    final family = PageFontLoader.familyFor(data.page);

    return SafeArea(
      child: Column(
        children: [
          PageChromeBar(
            theme: theme,
            right: data.juzName,
            left: 'سُورَةُ ${data.surahNames.first.nameAr}',
            onChromeAction: onChromeAction,
          ),
          Expanded(
            child: InteractiveViewer(
              maxScale: 4,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final lineCount = lines.isEmpty ? 15 : lines.length;
                  final lineHeight = constraints.maxHeight / lineCount;
                  final fontSize = lineHeight * 0.5;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Column(
                      children: [
                        for (final line in lines)
                          SizedBox(
                            height: lineHeight,
                            width: double.infinity,
                            child:
                                _buildLine(line, wordsByLine, family, fontSize),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          PageChromeBar(
            theme: theme,
            right: 'الحزب ${toArabicDigits(data.hizb)} · '
                'الربع ${toArabicDigits(((data.rub - 1) % 4) + 1)}',
            left: 'الصفحة ${toArabicDigits(data.page)}',
          ),
        ],
      ),
    );
  }

  Widget _buildLine(
    MushafLine line,
    Map<int, List<PageWord>> wordsByLine,
    String family,
    double fontSize,
  ) {
    switch (line.lineType) {
      case 'surah_name':
        final surah = data.surahNames
            .where((s) => s.id == line.surahId)
            .firstOrNull;
        if (surah == null) return const SizedBox.shrink();
        return FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: 400,
            child: SurahHeaderFrame(
              surah: surah,
              withBasmala: false,
              theme: theme,
              fontSize: 22,
            ),
          ),
        );
      case 'basmallah':
        return FittedBox(
          fit: BoxFit.contain,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              kBasmala,
              style: TextStyle(
                fontFamily: kHafsFont,
                fontSize: fontSize * 0.8,
                color: theme.quranText,
              ),
              textDirection: TextDirection.rtl,
            ),
          ),
        );
      default:
        final words = wordsByLine[line.line] ?? const <PageWord>[];
        if (words.isEmpty) return const SizedBox.shrink();
        final texts = [
          for (final w in words) w.textV2 ?? w.textHafs,
        ];
        return FittedBox(
          fit: BoxFit.contain,
          child: QuranTextRun(
            words: words,
            displayTexts: texts,
            fontSize: fontSize,
            theme: theme,
            fontFamily: family,
            separator: '',
            textAlign: line.isCentered ? TextAlign.center : TextAlign.right,
            lineHeight: 1.4,
            markerScale: 1.0,
            useDrawnMarkers: false,
            glossedWordIds: glossedWordIds,
            highlightedAyahId: highlightedAyah,
            markedAyahIds: markedAyahIds,
            onWordTap: onWordTap,
            onAyahLongPress: onAyahLongPress,
          ),
        );
    }
  }
}
