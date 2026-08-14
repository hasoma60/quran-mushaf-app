import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/db/user_db.dart';

void main() {
  late UserDb db;

  setUp(() {
    db = UserDb.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('toggleAzkarFavorite يضيف ثم يزيل', () async {
    expect(await db.toggleAzkarFavorite(5), isTrue);
    expect(await db.toggleAzkarFavorite(5), isFalse);
    expect(await db.toggleAzkarFavorite(5), isTrue);
  });

  test('watchAzkarFavoriteIds يبث المجموعة الحية', () async {
    await db.toggleAzkarFavorite(3);
    await db.toggleAzkarFavorite(7);
    expect(await db.watchAzkarFavoriteIds().first, {3, 7});

    await db.toggleAzkarFavorite(3);
    expect(await db.watchAzkarFavoriteIds().first, {7});
  });

  test('جداول الإصدار الأول ما زالت تعمل بعد الترقية (onCreate ينشئ الكل)',
      () async {
    expect(await db.toggleBookmark(42), isTrue);
    expect(await db.isBookmarked(42), isTrue);
    await db.setState('tasbih:count', '33');
    expect(await db.getState('tasbih:count'), '33');
  });
}
