import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import '../arabic/arabic_normalizer.dart';

part 'user_db.g.dart';

/// العلامات المرجعية.
class Bookmarks extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get ayahId => integer()();
  IntColumn get color => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// الملاحظات على الآيات.
class Notes extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get ayahId => integer()();
  TextColumn get body => text()();
  TextColumn get bodyPlain => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

/// حالة القراءة والإعدادات المفتاحية (آخر صفحة، وضع العرض...).
class ReadingState extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// ملفات الصوت المحملة.
class DownloadedAudio extends Table {
  TextColumn get reciterId => text()();
  IntColumn get surah => integer()();
  TextColumn get path => text()();
  IntColumn get bytes => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {reciterId, surah};
}

/// أبواب الأذكار المفضلة (حصن المسلم).
class AzkarFavorites extends Table {
  IntColumn get chapterId => integer()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {chapterId};
}

@DriftDatabase(
    tables: [Bookmarks, Notes, ReadingState, DownloadedAudio, AzkarFavorites])
class UserDb extends _$UserDb {
  UserDb(File file) : super(NativeDatabase.createInBackground(file));

  UserDb.forTesting(super.executor);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) await m.createTable(azkarFavorites);
        },
      );

  // -------------------------------------------------------------------------
  // العلامات
  // -------------------------------------------------------------------------

  Stream<List<Bookmark>> watchBookmarks() =>
      (select(bookmarks)..orderBy([(b) => OrderingTerm.desc(b.createdAt)]))
          .watch();

  Stream<Set<int>> watchBookmarkedAyahIds() => select(bookmarks)
      .watch()
      .map((rows) => rows.map((b) => b.ayahId).toSet());

  /// يعيد true إذا أُضيفت العلامة، وfalse إذا أُزيلت.
  Future<bool> toggleBookmark(int ayahId, {int color = 0}) async {
    final existing = await (select(bookmarks)
          ..where((b) => b.ayahId.equals(ayahId)))
        .get();
    if (existing.isEmpty) {
      await into(bookmarks)
          .insert(BookmarksCompanion.insert(ayahId: ayahId, color: Value(color)));
      return true;
    }
    await (delete(bookmarks)..where((b) => b.ayahId.equals(ayahId))).go();
    return false;
  }

  Future<bool> isBookmarked(int ayahId) async {
    final rows = await (select(bookmarks)
          ..where((b) => b.ayahId.equals(ayahId)))
        .get();
    return rows.isNotEmpty;
  }

  // -------------------------------------------------------------------------
  // الملاحظات
  // -------------------------------------------------------------------------

  Stream<List<Note>> watchNotes() =>
      (select(notes)..orderBy([(n) => OrderingTerm.desc(n.updatedAt)])).watch();

  Stream<Set<int>> watchNotedAyahIds() =>
      select(notes).watch().map((rows) => rows.map((n) => n.ayahId).toSet());

  Future<List<Note>> notesForAyah(int ayahId) =>
      (select(notes)..where((n) => n.ayahId.equals(ayahId))).get();

  Future<int> upsertNote({int? id, required int ayahId, required String body}) {
    final plain = normalizeArabic(body);
    if (id == null) {
      return into(notes).insert(
        NotesCompanion.insert(ayahId: ayahId, body: body, bodyPlain: plain),
      );
    }
    return (update(notes)..where((n) => n.id.equals(id))).write(
      NotesCompanion(
        body: Value(body),
        bodyPlain: Value(plain),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> deleteNote(int id) =>
      (delete(notes)..where((n) => n.id.equals(id))).go();

  Future<List<Note>> searchNotes(String query) {
    final q = '%${normalizeArabic(query)}%';
    return (select(notes)..where((n) => n.bodyPlain.like(q))).get();
  }

  // -------------------------------------------------------------------------
  // الأذكار المفضلة
  // -------------------------------------------------------------------------

  Stream<Set<int>> watchAzkarFavoriteIds() => select(azkarFavorites)
      .watch()
      .map((rows) => rows.map((f) => f.chapterId).toSet());

  /// يعيد true إذا أُضيف الباب للمفضلة، وfalse إذا أُزيل.
  Future<bool> toggleAzkarFavorite(int chapterId) async {
    final existing = await (select(azkarFavorites)
          ..where((f) => f.chapterId.equals(chapterId)))
        .get();
    if (existing.isEmpty) {
      await into(azkarFavorites)
          .insert(AzkarFavoritesCompanion.insert(chapterId: Value(chapterId)));
      return true;
    }
    await (delete(azkarFavorites)
          ..where((f) => f.chapterId.equals(chapterId)))
        .go();
    return false;
  }

  // -------------------------------------------------------------------------
  // حالة القراءة
  // -------------------------------------------------------------------------

  Future<void> setState(String key, String value) =>
      into(readingState).insertOnConflictUpdate(
        ReadingStateCompanion.insert(key: key, value: value),
      );

  Future<String?> getState(String key) async {
    final row = await (select(readingState)..where((s) => s.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }
}
