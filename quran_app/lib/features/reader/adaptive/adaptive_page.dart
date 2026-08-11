import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/arabic/arabic_digits.dart';
import '../../../core/db/db_providers.dart';
import '../../../core/db/models.dart';
import '../../../core/settings/settings_providers.dart';
import '../../../core/theme/mushaf_theme.dart';
import '../mushaf/page_font_loader.dart';
import '../page_chrome_bar.dart';
import '../reader_providers.dart';
import 'page_segments.dart';
import 'quran_text_run.dart';
import 'surah_header_frame.dart';

/// إجراءات شريط الرأس.
enum ChromeAction { openIndex, openSearch, openBookmarks, openSettings }

/// جاهزية خطوط صفحات المصحف اللازمة لعرض الصفحة المتكيفة بحروف المطبوعة.
/// يعيد false إن غاب أي ملف خط — فنرجع لخط حفص الرقمي بدل كسر العرض.
final pageGlyphFontsProvider = FutureProvider.family<bool, int>((ref, page) async {
  final data = await ref.watch(pageDataProvider(page).future);
  final needed = <int>{
    for (final w in data.words)
      if (w.page == page && w.textV2 != null && w.v2page != null) w.v2page!,
  };
  if (needed.isEmpty) return false;
  final results = await Future.wait(
      [for (final p in needed) PageFontLoader.instance.ensureLoaded(p)]);
  PageFontLoader.instance.prefetch(page);
  return results.every((ok) => ok);
});

/// صفحة قراءة متكيفة كاملة: رأس (الجزء/السورة)، النص، تذييل (الحزب/الصفحة).
class AdaptivePage extends ConsumerWidget {
  const AdaptivePage({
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
    final fontSize = ref.watch(fontSizeProvider);
    final dataAsync = ref.watch(pageDataProvider(page));
    final highlightedAyah = ref.watch(highlightedAyahProvider);
    final marked = ref.watch(markedAyahIdsProvider).value ?? const <int>{};
    final showGlossed = ref.watch(highlightGlossedProvider);
    final wantPrint =
        ref.watch(quranFontStyleProvider) == QuranFontStyle.print;
    // خطوط الصفحات جاهزة؟ أثناء التحميل الأول نعرض مؤشرًا بدل وميض خط بديل.
    final glyphFonts =
        wantPrint ? ref.watch(pageGlyphFontsProvider(page)) : null;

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
          data: (data) {
            if (glyphFonts is AsyncLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            final printGlyphs = glyphFonts?.value ?? false;
            return _PageBody(
              data: data,
              theme: theme,
              fontSize: fontSize,
              printGlyphs: printGlyphs,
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
    );
  }
}

class _PageBody extends StatelessWidget {
  const _PageBody({
    required this.data,
    required this.theme,
    required this.fontSize,
    required this.highlightedAyah,
    required this.markedAyahIds,
    this.printGlyphs = false,
    this.glossedWordIds = const {},
    this.onWordTap,
    this.onAyahLongPress,
    this.onChromeAction,
  });

  final QuranPageData data;
  final MushafTheme theme;
  final double fontSize;

  /// عرض الكلمات بحروف خط صفحتها المطبوعة (خط عثمان طه).
  final bool printGlyphs;
  final int? highlightedAyah;
  final Set<int> markedAyahIds;
  final Set<int> glossedWordIds;
  final WordTapCallback? onWordTap;
  final AyahLongPressCallback? onAyahLongPress;
  final ValueChanged<ChromeAction>? onChromeAction;

  @override
  Widget build(BuildContext context) {
    final segments = buildPageSegments(data, printGlyphs: printGlyphs);
    final topSurah = data.surahNames.first;
    final rubInHizb = ((data.rub - 1) % 4) + 1;

    return SafeArea(
      child: Column(
        children: [
          PageChromeBar(
            theme: theme,
            right: data.juzName,
            left: 'سُورَةُ ${topSurah.nameAr}',
            onChromeAction: onChromeAction,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final segment in segments)
                    switch (segment) {
                      SurahHeaderSegment(:final surah, :final withBasmala) =>
                        SurahHeaderFrame(
                          surah: surah,
                          withBasmala: withBasmala,
                          theme: theme,
                          fontSize: fontSize,
                        ),
                      TextRunSegment(
                        :final words,
                        :final displayTexts,
                        :final fontFamilies,
                      ) =>
                        QuranTextRun(
                          words: words,
                          displayTexts: displayTexts,
                          fontFamilies: fontFamilies,
                          // حروف خطوط الصفحات أصغر بصريًا من حفص الرقمي
                          // عند نفس الحجم — نعوّض لتحافظ درجة الخط على أثرها.
                          fontSize: printGlyphs ? fontSize * 1.18 : fontSize,
                          lineHeight: printGlyphs ? 1.7 : 2.0,
                          markerScale: printGlyphs ? 1.0 : 0.92,
                          useDrawnMarkers: !printGlyphs,
                          theme: theme,
                          highlightedAyahId: highlightedAyah,
                          markedAyahIds: markedAyahIds,
                          glossedWordIds: glossedWordIds,
                          onWordTap: onWordTap,
                          onAyahLongPress: onAyahLongPress,
                        ),
                    },
                ],
              ),
            ),
          ),
          PageChromeBar(
            theme: theme,
            right: 'الحزب ${toArabicDigits(data.hizb)} · '
                'الربع ${toArabicDigits(rubInHizb)}',
            left: 'الصفحة ${toArabicDigits(data.page)}',
          ),
        ],
      ),
    );
  }
}
