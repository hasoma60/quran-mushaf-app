import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/db_providers.dart';

/// آية مظللة مؤقتًا (قفزة بحث أو تشغيل صوتي).
typedef HighlightedAyah = ({int ayahId, int page});

class HighlightedAyahNotifier extends Notifier<HighlightedAyah?> {
  Timer? _clearTimer;

  @override
  HighlightedAyah? build() {
    ref.onDispose(() => _clearTimer?.cancel());
    return null;
  }

  /// تظليل مؤقت (قفزة بحث) يزول بعد مدة.
  void flash(int ayahId, int page,
      {Duration duration = const Duration(seconds: 3)}) {
    _clearTimer?.cancel();
    state = (ayahId: ayahId, page: page);
    _clearTimer = Timer(duration, () => state = null);
  }

  /// تظليل مستمر (التشغيل الصوتي).
  void hold(int ayahId, int page) {
    _clearTimer?.cancel();
    state = (ayahId: ayahId, page: page);
  }

  void clear() {
    _clearTimer?.cancel();
    state = null;
  }
}

final highlightedAyahProvider =
    NotifierProvider<HighlightedAyahNotifier, HighlightedAyah?>(
        HighlightedAyahNotifier.new);

final _bookmarkedIdsProvider = StreamProvider<Set<int>>(
  (ref) => ref.watch(userDbProvider).watchBookmarkedAyahIds(),
);

final _notedIdsProvider = StreamProvider<Set<int>>(
  (ref) => ref.watch(userDbProvider).watchNotedAyahIds(),
);

/// الآيات التي عليها علامة أو ملاحظة (لمؤشر خفيف في الصفحة).
final markedAyahIdsProvider = Provider<AsyncValue<Set<int>>>((ref) {
  final bookmarked = ref.watch(_bookmarkedIdsProvider);
  final noted = ref.watch(_notedIdsProvider);
  return AsyncValue.data({
    ...bookmarked.value ?? const <int>{},
    ...noted.value ?? const <int>{},
  });
});

/// الصفحة الحالية — تُحفظ تلقائيًا لاستئناف القراءة.
class CurrentPageNotifier extends Notifier<int> {
  Timer? _saveTimer;
  static const stateKey = 'lastPage';

  @override
  int build() {
    ref.onDispose(() => _saveTimer?.cancel());
    return 1;
  }

  Future<void> restore() async {
    final saved = await ref.read(userDbProvider).getState(stateKey);
    final page = int.tryParse(saved ?? '');
    if (page != null && page >= 1 && page <= 604) {
      state = page;
    }
  }

  void set(int page) {
    if (page < 1 || page > 604 || page == state) return;
    state = page;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 1), () async {
      final userDb = ref.read(userDbProvider);
      await userDb.setState(stateKey, '$page');
      // موضع القراءة الأخير داخل كل سورة — للعودة إليه من الفهرس.
      final surahIds =
          await ref.read(quranDbProvider).surahIdsOfPage(page);
      for (final id in surahIds) {
        await userDb.setState('surahLast:$id', '$page');
      }
    });
    // تسخين الصفحات المجاورة مسبقًا لتقليب فوري.
    for (final p in [page - 1, page + 1, page + 2]) {
      if (p >= 1 && p <= 604) {
        ref.read(pageDataProvider(p).future).ignore();
      }
    }
  }
}

final currentPageProvider =
    NotifierProvider<CurrentPageNotifier, int>(CurrentPageNotifier.new);
