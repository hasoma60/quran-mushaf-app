import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/arabic/arabic_digits.dart';
import '../../../core/db/db_providers.dart';
import '../../../core/db/models.dart';
import '../../../core/settings/settings_providers.dart';
import '../../../core/theme/mushaf_theme.dart';
import '../reader_providers.dart';
import 'page_segments.dart';
import 'quran_text_run.dart';
import 'surah_header_frame.dart';

/// إجراءات شريط الرأس.
enum ChromeAction { openIndex, openSearch, openBookmarks, openSettings }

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
          data: (data) => _PageBody(
            data: data,
            theme: theme,
            fontSize: fontSize,
            highlightedAyah:
                highlightedAyah?.page == page ? highlightedAyah?.ayahId : null,
            markedAyahIds: marked,
            onWordTap: onWordTap,
            onAyahLongPress: onAyahLongPress,
            onChromeAction: onChromeAction,
          ),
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
    this.onWordTap,
    this.onAyahLongPress,
    this.onChromeAction,
  });

  final QuranPageData data;
  final MushafTheme theme;
  final double fontSize;
  final int? highlightedAyah;
  final Set<int> markedAyahIds;
  final WordTapCallback? onWordTap;
  final AyahLongPressCallback? onAyahLongPress;
  final ValueChanged<ChromeAction>? onChromeAction;

  @override
  Widget build(BuildContext context) {
    final segments = buildPageSegments(data);
    final lastSurah = data.surahNames.last;
    final rubInHizb = ((data.rub - 1) % 4) + 1;

    return SafeArea(
      child: Column(
        children: [
          _ChromeBar(
            theme: theme,
            right: data.juzName,
            left: 'سُورَةُ ${lastSurah.nameAr}',
            actions: onChromeAction == null
                ? null
                : [
                    _ChromeIcon(
                      icon: Icons.list_alt,
                      tooltip: 'الفهرس',
                      theme: theme,
                      onTap: () => onChromeAction!(ChromeAction.openIndex),
                    ),
                    _ChromeIcon(
                      icon: Icons.search,
                      tooltip: 'البحث',
                      theme: theme,
                      onTap: () => onChromeAction!(ChromeAction.openSearch),
                    ),
                    _ChromeIcon(
                      icon: Icons.bookmarks_outlined,
                      tooltip: 'العلامات والملاحظات',
                      theme: theme,
                      onTap: () => onChromeAction!(ChromeAction.openBookmarks),
                    ),
                    _ChromeIcon(
                      icon: Icons.settings_outlined,
                      tooltip: 'الإعدادات',
                      theme: theme,
                      onTap: () => onChromeAction!(ChromeAction.openSettings),
                    ),
                  ],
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
                      TextRunSegment(:final words, :final displayTexts) =>
                        QuranTextRun(
                          words: words,
                          displayTexts: displayTexts,
                          fontSize: fontSize,
                          theme: theme,
                          highlightedAyahId: highlightedAyah,
                          markedAyahIds: markedAyahIds,
                          onWordTap: onWordTap,
                          onAyahLongPress: onAyahLongPress,
                        ),
                    },
                ],
              ),
            ),
          ),
          _ChromeBar(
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

class _ChromeBar extends StatelessWidget {
  const _ChromeBar({
    required this.theme,
    required this.right,
    required this.left,
    this.actions,
  });

  final MushafTheme theme;
  final String right;
  final String left;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: theme.chromeBar,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          Text(
            right,
            style: TextStyle(
              color: theme.chromeText,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          Expanded(
            child: Text(
              left,
              textAlign: actions == null ? TextAlign.left : TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: theme.chromeText,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ...?actions,
        ],
      ),
    );
  }
}

class _ChromeIcon extends StatelessWidget {
  const _ChromeIcon({
    required this.icon,
    required this.tooltip,
    required this.theme,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final MushafTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
      tooltip: tooltip,
      onPressed: onTap,
      icon: Icon(icon, size: 20, color: theme.chromeText),
    );
  }
}
