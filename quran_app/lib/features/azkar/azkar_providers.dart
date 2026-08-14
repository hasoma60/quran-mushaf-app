import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/azkar_db.dart';
import '../../core/db/db_providers.dart';
import '../../core/db/models.dart';

/// يُهيّأ في main بعد التمهيد (نسخ قاعدة بيانات الأذكار).
final azkarDbProvider = Provider<AzkarDb>(
  (ref) => throw UnimplementedError('overridden in main'),
);

/// أبواب حصن المسلم مرتبة بترتيب الكتاب.
final azkarChaptersProvider = FutureProvider<List<AzkarChapter>>(
  (ref) => ref.watch(azkarDbProvider).allChapters(),
);

/// أذكار باب واحد.
final azkarItemsProvider = FutureProvider.family<List<AzkarItem>, int>(
  (ref, chapterId) => ref.watch(azkarDbProvider).itemsOfChapter(chapterId),
);

/// معرفات الأبواب المفضلة — بث حي من user.db.
final azkarFavoriteIdsProvider = StreamProvider<Set<int>>(
  (ref) => ref.watch(userDbProvider).watchAzkarFavoriteIds(),
);
