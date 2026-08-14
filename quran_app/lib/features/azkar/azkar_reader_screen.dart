import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/arabic/arabic_digits.dart';
import '../../core/db/models.dart';
import '../../core/settings/settings_providers.dart';
import '../../core/theme/mushaf_theme.dart';
import '../reader/adaptive/page_segments.dart' show kHafsFont;
import 'azkar_providers.dart';
import 'azkar_utils.dart';

/// قارئ باب من أبواب حصن المسلم: ذكر واحد في كل صفحة مع عدّاد باللمس.
class AzkarReaderScreen extends ConsumerStatefulWidget {
  const AzkarReaderScreen({super.key, required this.chapterId});

  final int chapterId;

  @override
  ConsumerState<AzkarReaderScreen> createState() => _AzkarReaderScreenState();
}

class _AzkarReaderScreenState extends ConsumerState<AzkarReaderScreen> {
  final _pageController = PageController();
  final Map<int, int> _done = {};
  int _index = 0;
  bool _chapterComplete = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _tap(AzkarItem item, List<AzkarItem> items) {
    final done = _done[item.id] ?? 0;
    if (done >= item.count) return;
    setState(() => _done[item.id] = done + 1);
    if (ref.read(tasbihVibrateProvider)) HapticFeedback.lightImpact();
    if (done + 1 >= item.count) {
      if (ref.read(tasbihVibrateProvider)) HapticFeedback.mediumImpact();
      final isLast = item.id == items.last.id;
      if (isLast) {
        Future.delayed(const Duration(milliseconds: 350), () {
          if (!mounted) return;
          setState(() => _chapterComplete = true);
          if (ref.read(tasbihVibrateProvider)) HapticFeedback.heavyImpact();
        });
      } else if (ref.read(azkarAutoAdvanceProvider)) {
        Future.delayed(const Duration(milliseconds: 350), () {
          if (!mounted) return;
          _pageController.nextPage(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        });
      }
    }
  }

  void _resetItem(AzkarItem item) {
    if ((_done[item.id] ?? 0) == 0) return;
    setState(() => _done[item.id] = 0);
    HapticFeedback.selectionClick();
  }

  void _restart() {
    setState(() {
      _done.clear();
      _chapterComplete = false;
      _index = 0;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pageController.hasClients) _pageController.jumpToPage(0);
    });
  }

  Future<void> _copy(AzkarItem item, String chapterName) async {
    await Clipboard.setData(
        ClipboardData(text: '${item.text}\n\n$chapterName — حصن المسلم'));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('✓ تم نسخ الذكر'),
        duration: Duration(milliseconds: 1500),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(mushafThemeProvider);
    final autoAdvance = ref.watch(azkarAutoAdvanceProvider);
    final chapters = ref.watch(azkarChaptersProvider);
    final items = ref.watch(azkarItemsProvider(widget.chapterId));

    final chapterName = chapters.value
            ?.where((c) => c.id == widget.chapterId)
            .firstOrNull
            ?.name ??
        'الأذكار';

    return Scaffold(
      backgroundColor: theme.paper,
      appBar: AppBar(
        backgroundColor: theme.chromeBar,
        foregroundColor: theme.chromeText,
        title: Text(chapterName, style: const TextStyle(fontSize: 17)),
        actions: [
          IconButton(
            icon: Icon(
              Icons.fast_forward,
              color: autoAdvance
                  ? theme.marker
                  : theme.chromeText.withValues(alpha: 0.4),
            ),
            tooltip: autoAdvance
                ? 'إيقاف الانتقال التلقائي'
                : 'تفعيل الانتقال التلقائي',
            onPressed: () =>
                ref.read(azkarAutoAdvanceProvider.notifier).set(!autoAdvance),
          ),
        ],
      ),
      body: items.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) {
          if (list.isEmpty) {
            return Center(
              child: Text('لا أذكار في هذا الباب',
                  style:
                      TextStyle(color: theme.uiText.withValues(alpha: 0.6))),
            );
          }
          if (_chapterComplete) {
            return _CompletionView(chapterName: chapterName, onRestart: _restart);
          }
          final current = list[_index.clamp(0, list.length - 1)];
          return Column(
            children: [
              Container(
                color: theme.chromeBar,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'الذكر ${toArabicDigits(_index + 1)} من ${toArabicDigits(list.length)}',
                      style: TextStyle(
                          color: theme.chromeText,
                          fontSize: 14,
                          fontWeight: FontWeight.w600),
                    ),
                    Text(
                      countLabel(current.count),
                      style: TextStyle(color: theme.marker, fontSize: 14),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: list.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (context, i) =>
                      _buildItemPage(theme, list[i], list, chapterName),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildItemPage(MushafTheme theme, AzkarItem item,
      List<AzkarItem> items, String chapterName) {
    final fontSize = ref.watch(fontSizeProvider) * 0.8;
    final done = _done[item.id] ?? 0;
    final remaining = item.count - done;
    final completed = remaining <= 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => _tap(item, items),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.frameFill,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: completed ? theme.marker : theme.frame,
                    width: completed ? 1.6 : 1,
                  ),
                ),
                child: Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        child: Text(
                          item.text,
                          textAlign: TextAlign.justify,
                          style: TextStyle(
                            fontFamily: kHafsFont,
                            fontSize: fontSize,
                            height: 2.0,
                            color: theme.quranText,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        IconButton(
                          icon: Icon(Icons.copy,
                              size: 20,
                              color: theme.uiText.withValues(alpha: 0.65)),
                          tooltip: 'نسخ',
                          onPressed: () => _copy(item, chapterName),
                        ),
                        IconButton(
                          icon: Icon(Icons.share,
                              size: 20,
                              color: theme.uiText.withValues(alpha: 0.65)),
                          tooltip: 'مشاركة',
                          onPressed: () => SharePlus.instance.share(ShareParams(
                              text:
                                  '${item.text}\n\n$chapterName — حصن المسلم')),
                        ),
                        const Spacer(),
                        Text(
                          'اضغط على البطاقة للعدّ',
                          style: TextStyle(
                              fontSize: 12,
                              color: theme.uiText.withValues(alpha: 0.45)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: () => _tap(item, items),
            onLongPress: () => _resetItem(item),
            child: Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.frameFill,
                border: Border.all(color: theme.marker, width: 3),
              ),
              child: Center(
                child: completed
                    ? Icon(Icons.check, color: theme.marker, size: 40)
                    : Text(
                        toArabicDigits(remaining),
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.bold,
                          color: theme.uiText,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompletionView extends ConsumerWidget {
  const _CompletionView({required this.chapterName, required this.onRestart});

  final String chapterName;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(mushafThemeProvider);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_outline, size: 72, color: theme.marker),
            const SizedBox(height: 16),
            Text(
              'تقبّل الله',
              style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: theme.uiText),
            ),
            const SizedBox(height: 8),
            Text(
              'اكتملت «$chapterName»',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 17, color: theme.uiText.withValues(alpha: 0.75)),
            ),
            const SizedBox(height: 28),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: onRestart,
                  icon: const Icon(Icons.replay),
                  label: const Text('إعادة'),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('عودة'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
