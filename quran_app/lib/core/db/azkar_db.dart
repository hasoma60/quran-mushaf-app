import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import 'models.dart';

/// قاعدة بيانات الأذكار المجهزة مسبقًا (حصن المسلم، قراءة فقط) — تُفتح بعد
/// نسخها من الأصول في أول تشغيل، وتعمل استعلاماتها في عزلة خلفية.
class AzkarDb {
  AzkarDb(File file) : _db = _RawDb(NativeDatabase.createInBackground(file));

  final _RawDb _db;

  Future<void> close() => _db.close();

  // -------------------------------------------------------------------------
  // الأبواب
  // -------------------------------------------------------------------------

  Future<List<AzkarChapter>> allChapters() async {
    final rows = await _db.customSelect(
      'SELECT * FROM azkar_chapters ORDER BY sort',
    ).get();
    return [
      for (final r in rows)
        AzkarChapter(
          id: r.read<int>('id'),
          name: r.read<String>('name'),
          sort: r.read<int>('sort'),
        ),
    ];
  }

  Future<AzkarChapter?> chapterById(int id) async {
    final rows = await _db.customSelect(
      'SELECT * FROM azkar_chapters WHERE id = ?',
      variables: [Variable.withInt(id)],
    ).get();
    if (rows.isEmpty) return null;
    final r = rows.first;
    return AzkarChapter(
      id: r.read<int>('id'),
      name: r.read<String>('name'),
      sort: r.read<int>('sort'),
    );
  }

  /// أول باب يطابق اسمه النمط المعطى — تستعمله التذكيرات (الصباح/المساء).
  Future<int?> chapterIdByNameLike(String needle) async {
    final rows = await _db.customSelect(
      'SELECT id FROM azkar_chapters WHERE name LIKE ? ORDER BY sort LIMIT 1',
      variables: [Variable.withString(needle)],
    ).get();
    return rows.isEmpty ? null : rows.first.read<int>('id');
  }

  // -------------------------------------------------------------------------
  // الأذكار
  // -------------------------------------------------------------------------

  Future<List<AzkarItem>> itemsOfChapter(int chapterId) async {
    final rows = await _db.customSelect(
      'SELECT * FROM azkar_items WHERE chapter_id = ? ORDER BY sort',
      variables: [Variable.withInt(chapterId)],
    ).get();
    return [
      for (final r in rows)
        AzkarItem(
          id: r.read<int>('id'),
          chapterId: r.read<int>('chapter_id'),
          sort: r.read<int>('sort'),
          text: r.read<String>('text'),
          count: r.read<int>('count'),
        ),
    ];
  }

  // -------------------------------------------------------------------------
  // البحث
  // -------------------------------------------------------------------------

  Future<List<({int itemId, int chapterId, String snippet})>> searchAzkar(
    String ftsQuery, {
    int limit = 20,
  }) async {
    if (ftsQuery.isEmpty) return const [];
    final rows = await _db.customSelect(
      "SELECT f.rowid AS item_id, i.chapter_id AS chapter_id, "
      "snippet(azkar_fts, 0, '‹', '›', '…', 20) AS s "
      'FROM azkar_fts f JOIN azkar_items i ON i.id = f.rowid '
      'WHERE azkar_fts MATCH ?1 LIMIT ?2',
      variables: [Variable.withString(ftsQuery), Variable.withInt(limit)],
    ).get();
    return [
      for (final r in rows)
        (
          itemId: r.read<int>('item_id'),
          chapterId: r.read<int>('chapter_id'),
          snippet: r.readNullable<String>('s') ?? '',
        ),
    ];
  }
}

/// غلاف drift خام بدون جداول مولدة — كل الاستعلامات نصية على قاعدة جاهزة.
class _RawDb extends GeneratedDatabase {
  _RawDb(super.e);

  @override
  Iterable<TableInfo<Table, dynamic>> get allTables => const [];

  @override
  int get schemaVersion => 1;
}
