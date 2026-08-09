import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/db/db_providers.dart';
import '../../core/db/models.dart';
import '../../core/settings/settings_providers.dart';
import '../audio/audio_controller.dart';
import '../audio/mini_player.dart';
import '../bookmarks/bookmarks_screen.dart';
import '../navigation_index/index_screen.dart';
import '../search/search_screen.dart';
import '../settings/settings_sheet.dart';
import '../word_meaning/word_meaning_popup.dart';
import 'adaptive/adaptive_page.dart';
import 'ayah_action_sheet.dart';
import 'mushaf/mushaf_page.dart';
import 'reader_providers.dart';

/// شاشة القراءة الرئيسية: تصفح صفحات المصحف الـ٦٠٤.
class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({super.key});

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen> {
  PageController? _controller;

  @override
  void initState() {
    super.initState();
    // استعادة آخر موضع قراءة ثم إنشاء المتحكم.
    Future.microtask(() async {
      await ref.read(currentPageProvider.notifier).restore();
      if (!mounted) return;
      setState(() {
        _controller = PageController(
          initialPage: ref.read(currentPageProvider) - 1,
        );
      });
    });
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _onWordTap(PageWord word, Rect rect) async {
    if (word.isAyahMarker) {
      // نقرة على رقم الآية = ورقة إجراءات الآية.
      await showAyahActionSheet(context, ref, word.ayahId);
      return;
    }
    final db = ref.read(quranDbProvider);
    final exact = await db.glossForWordId(word.id);
    final glosses =
        exact != null ? const <WordGloss>[] : await db.glossesForAyah(word.ayahId);
    if (!mounted) return;
    WordMeaningPopup.show(
      context: context,
      word: word,
      wordRect: rect,
      exactGloss: exact,
      ayahGlosses: glosses,
      theme: ref.read(mushafThemeProvider),
    );
  }

  void _onAyahLongPress(int ayahId, Offset pos) {
    WordMeaningPopup.dismiss();
    showAyahActionSheet(context, ref, ayahId);
  }

  void _onChromeAction(ChromeAction action) {
    WordMeaningPopup.dismiss();
    switch (action) {
      case ChromeAction.openIndex:
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const IndexScreen()));
      case ChromeAction.openSearch:
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const SearchScreen()));
      case ChromeAction.openBookmarks:
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const BookmarksScreen()));
      case ChromeAction.openSettings:
        showSettingsSheet(context, ref);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(mushafThemeProvider);
    final controller = _controller;

    // قفزات خارجية (فهرس/بحث) تحرك المصحف للصفحة المطلوبة.
    ref.listen(currentPageProvider, (previous, next) {
      final c = _controller;
      if (c == null || !c.hasClients) return;
      final current = (c.page ?? (next - 1)).round() + 1;
      if (current != next) {
        c.jumpToPage(next - 1);
      }
    });

    ref.listen(keepAwakeProvider, (_, enabled) {
      WakelockPlus.toggle(enable: enabled);
    });

    // شريط التشغيل يُركّب فقط أثناء التلاوة — وجوده فارغًا يسلب الصفحة
    // هامش شريط التنقل السفلي فتختفي أسفلها خلفه.
    final audioActive = ref.watch(audioControllerProvider) != null;

    return PopScope(
      // زر الرجوع لا يغلق التطبيق — يفتح الفهرس بدلًا من ذلك.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          WordMeaningPopup.dismiss();
          Navigator.push(context,
              MaterialPageRoute(builder: (_) => const IndexScreen()));
        }
      },
      child: Scaffold(
      backgroundColor: theme.paper,
      bottomNavigationBar: audioActive ? const MiniPlayer() : null,
      body: controller == null
          ? const Center(child: CircularProgressIndicator())
          : PageView.builder(
              controller: controller,
              allowImplicitScrolling: true,
              itemCount: 604,
              onPageChanged: (index) {
                WordMeaningPopup.dismiss();
                ref.read(currentPageProvider.notifier).set(index + 1);
              },
              itemBuilder: (context, index) =>
                  ref.watch(readerModeProvider) == ReaderMode.mushaf
                      ? MushafPage(
                          page: index + 1,
                          onWordTap: _onWordTap,
                          onAyahLongPress: _onAyahLongPress,
                          onChromeAction: _onChromeAction,
                        )
                      : AdaptivePage(
                          page: index + 1,
                          onWordTap: _onWordTap,
                          onAyahLongPress: _onAyahLongPress,
                          onChromeAction: _onChromeAction,
                        ),
            ),
      ),
    );
  }
}
