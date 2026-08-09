import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'models.dart';
import 'quran_db.dart';
import 'user_db.dart';

/// يُهيّآن في main بعد التمهيد (نسخ قاعدة البيانات).
final quranDbProvider = Provider<QuranDb>(
  (ref) => throw UnimplementedError('overridden in main'),
);

final userDbProvider = Provider<UserDb>(
  (ref) => throw UnimplementedError('overridden in main'),
);

/// بيانات صفحة كاملة مع إبقائها حية في ذاكرة تخزين (تصفح سلس).
final pageDataProvider =
    FutureProvider.autoDispose.family<QuranPageData, int>((ref, page) async {
  // تبقى الصفحة محفوظة ما دامت قريبة من صفحة القراءة الحالية.
  ref.keepAlive();
  return ref.watch(quranDbProvider).pageData(page);
});

final surahListProvider = FutureProvider<List<Surah>>(
  (ref) => ref.watch(quranDbProvider).allSurahs(),
);

final juzListProvider = FutureProvider<List<({int id, String nameAr, int page})>>(
  (ref) => ref.watch(quranDbProvider).allJuzs(),
);
