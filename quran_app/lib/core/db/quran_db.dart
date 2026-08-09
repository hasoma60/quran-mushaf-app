import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import 'models.dart';

/// قاعدة بيانات القرآن المجهزة مسبقًا (قراءة فقط) — تُفتح بعد نسخها من
/// الأصول في أول تشغيل، وتعمل استعلاماتها في عزلة خلفية.
class QuranDb {
  QuranDb(File file)
      : _db = _RawDb(NativeDatabase.createInBackground(
          file,
          readPool: 4,
        ));

  final _RawDb _db;

  Future<void> close() => _db.close();

  // -------------------------------------------------------------------------
  // الصفحات
  // -------------------------------------------------------------------------

  Future<QuranPageData> pageData(int page) async {
    final wordRows = await _db.customSelect(
      'SELECT * FROM words WHERE page = ?1 OR v2page = ?1 ORDER BY id',
      variables: [Variable.withInt(page)],
    ).get();
    final words = [
      for (final r in wordRows)
        PageWord(
          id: r.read<int>('id'),
          ayahId: r.read<int>('ayah_id'),
          pos: r.read<int>('pos'),
          page: r.read<int>('page'),
          v2page: r.readNullable<int>('v2page'),
          line15: r.readNullable<int>('line15'),
          textHafs: r.read<String>('text_hafs'),
          textV2: r.readNullable<String>('text_v2'),
          textUthmani: r.readNullable<String>('text_uthmani'),
          isAyahMarker: r.read<int>('is_ayah_marker') == 1,
        ),
    ];

    final ayahRows = await _db.customSelect(
      'SELECT * FROM ayahs WHERE page = ? ORDER BY id',
      variables: [Variable.withInt(page)],
    ).get();
    final ayahs = <int, AyahMeta>{
      for (final r in ayahRows)
        r.read<int>('id'): AyahMeta(
          id: r.read<int>('id'),
          surahId: r.read<int>('surah_id'),
          ayahNum: r.read<int>('ayah_num'),
          page: r.read<int>('page'),
          juz: r.read<int>('juz'),
          hizb: r.read<int>('hizb'),
          rub: r.read<int>('rub'),
          sajdah: r.readNullable<int>('sajdah'),
          textUthmani: r.read<String>('text_uthmani'),
        ),
    };

    final lineRows = await _db.customSelect(
      'SELECT * FROM mushaf_lines WHERE page = ? ORDER BY line',
      variables: [Variable.withInt(page)],
    ).get();
    final lines = [
      for (final r in lineRows)
        MushafLine(
          page: r.read<int>('page'),
          line: r.read<int>('line'),
          lineType: r.read<String>('line_type'),
          isCentered: r.read<int>('is_centered') == 1,
          firstWordId: r.readNullable<int>('first_word_id'),
          lastWordId: r.readNullable<int>('last_word_id'),
          surahId: r.readNullable<int>('surah_id'),
        ),
    ];

    final surahIds = {
      for (final a in ayahs.values) a.surahId,
      for (final l in lines)
        if (l.surahId != null) l.surahId!,
    }.toList()
      ..sort();
    final surahs = await _surahsByIds(surahIds);

    final first = ayahs.values.first;
    final juzName = await _juzName(first.juz);

    final linkRows = await _db.customSelect(
      'SELECT l.word_id FROM word_gloss_links l '
      'JOIN words w ON w.id = l.word_id WHERE w.page = ?1 OR w.v2page = ?1',
      variables: [Variable.withInt(page)],
    ).get();
    final glossedIds = {for (final r in linkRows) r.read<int>('word_id')};

    return QuranPageData(
      page: page,
      words: words,
      ayahs: ayahs,
      lines: lines,
      juz: first.juz,
      juzName: juzName,
      hizb: first.hizb,
      rub: first.rub,
      surahNames: surahs,
      glossedWordIds: glossedIds,
    );
  }

  // -------------------------------------------------------------------------
  // السور والأجزاء
  // -------------------------------------------------------------------------

  Future<List<Surah>> allSurahs() async {
    final rows = await _db
        .customSelect('SELECT * FROM surahs ORDER BY id')
        .get();
    return [for (final r in rows) _surah(r)];
  }

  Future<List<Surah>> _surahsByIds(List<int> ids) async {
    if (ids.isEmpty) return const [];
    final marks = List.filled(ids.length, '?').join(',');
    final rows = await _db.customSelect(
      'SELECT * FROM surahs WHERE id IN ($marks) ORDER BY id',
      variables: [for (final id in ids) Variable.withInt(id)],
    ).get();
    return [for (final r in rows) _surah(r)];
  }

  Surah _surah(QueryRow r) => Surah(
        id: r.read<int>('id'),
        nameAr: r.read<String>('name_ar'),
        revelationPlace: r.read<String>('revelation_place'),
        ayahCount: r.read<int>('ayah_count'),
        startPage: r.read<int>('start_page'),
      );

  Future<String> _juzName(int juz) async {
    final rows = await _db.customSelect(
      'SELECT name_ar FROM juzs WHERE id = ?',
      variables: [Variable.withInt(juz)],
    ).get();
    return rows.isEmpty ? '' : rows.first.read<String>('name_ar');
  }

  Future<List<({int id, String nameAr, int page})>> allJuzs() async {
    final rows = await _db.customSelect(
      'SELECT j.id, j.name_ar, a.page FROM juzs j '
      'JOIN ayahs a ON a.id = j.first_ayah_id ORDER BY j.id',
    ).get();
    return [
      for (final r in rows)
        (
          id: r.read<int>('id'),
          nameAr: r.read<String>('name_ar'),
          page: r.read<int>('page'),
        ),
    ];
  }

  // -------------------------------------------------------------------------
  // الآيات
  // -------------------------------------------------------------------------

  Future<AyahMeta?> ayahById(int id) async {
    final rows = await _db.customSelect(
      'SELECT * FROM ayahs WHERE id = ?',
      variables: [Variable.withInt(id)],
    ).get();
    if (rows.isEmpty) return null;
    final r = rows.first;
    return AyahMeta(
      id: r.read<int>('id'),
      surahId: r.read<int>('surah_id'),
      ayahNum: r.read<int>('ayah_num'),
      page: r.read<int>('page'),
      juz: r.read<int>('juz'),
      hizb: r.read<int>('hizb'),
      rub: r.read<int>('rub'),
      sajdah: r.readNullable<int>('sajdah'),
      textUthmani: r.read<String>('text_uthmani'),
    );
  }

  Future<List<AyahMeta>> ayahsOfSurah(int surahId) async {
    final rows = await _db.customSelect(
      'SELECT * FROM ayahs WHERE surah_id = ? ORDER BY ayah_num',
      variables: [Variable.withInt(surahId)],
    ).get();
    return [
      for (final r in rows)
        AyahMeta(
          id: r.read<int>('id'),
          surahId: r.read<int>('surah_id'),
          ayahNum: r.read<int>('ayah_num'),
          page: r.read<int>('page'),
          juz: r.read<int>('juz'),
          hizb: r.read<int>('hizb'),
          rub: r.read<int>('rub'),
          sajdah: r.readNullable<int>('sajdah'),
          textUthmani: r.read<String>('text_uthmani'),
        ),
    ];
  }

  Future<List<int>> surahIdsOfPage(int page) async {
    final rows = await _db.customSelect(
      'SELECT DISTINCT surah_id FROM ayahs WHERE page = ?',
      variables: [Variable.withInt(page)],
    ).get();
    return [for (final r in rows) r.read<int>('surah_id')];
  }

  Future<int?> pageOfSurah(int surahId) async {
    final rows = await _db.customSelect(
      'SELECT start_page FROM surahs WHERE id = ?',
      variables: [Variable.withInt(surahId)],
    ).get();
    return rows.isEmpty ? null : rows.first.read<int>('start_page');
  }

  // -------------------------------------------------------------------------
  // معاني الكلمات
  // -------------------------------------------------------------------------

  /// الشرح المرتبط بكلمة بعينها (إن وُجد).
  Future<WordGloss?> glossForWordId(int wordId) async {
    final rows = await _db.customSelect(
      'SELECT g.* FROM word_gloss_links l '
      'JOIN word_glosses g ON g.ayah_id = l.ayah_id AND g.seq = l.seq '
      'WHERE l.word_id = ?',
      variables: [Variable.withInt(wordId)],
    ).get();
    if (rows.isEmpty) return null;
    final r = rows.first;
    return WordGloss(
      ayahId: r.read<int>('ayah_id'),
      seq: r.read<int>('seq'),
      phrase: r.read<String>('phrase'),
      phrasePlain: r.read<String>('phrase_plain'),
      meaning: r.read<String>('meaning'),
    );
  }

  Future<List<WordGloss>> glossesForAyah(int ayahId) async {
    final rows = await _db.customSelect(
      'SELECT * FROM word_glosses WHERE ayah_id = ? ORDER BY seq',
      variables: [Variable.withInt(ayahId)],
    ).get();
    return [
      for (final r in rows)
        WordGloss(
          ayahId: r.read<int>('ayah_id'),
          seq: r.read<int>('seq'),
          phrase: r.read<String>('phrase'),
          phrasePlain: r.read<String>('phrase_plain'),
          meaning: r.read<String>('meaning'),
        ),
    ];
  }

  // -------------------------------------------------------------------------
  // التفسير
  // -------------------------------------------------------------------------

  Future<List<({int id, String nameAr})>> tafsirBooks() async {
    final rows = await _db.customSelect(
      'SELECT id, name_ar FROM tafsir_books WHERE bundled = 1 ORDER BY id DESC',
    ).get();
    return [
      for (final r in rows)
        (id: r.read<int>('id'), nameAr: r.read<String>('name_ar')),
    ];
  }

  Future<TafsirEntry?> tafsirForAyah(int bookId, int ayahId) async {
    final rows = await _db.customSelect(
      'SELECT * FROM tafsirs WHERE book_id = ? AND ? BETWEEN from_ayah_id '
      'AND to_ayah_id LIMIT 1',
      variables: [Variable.withInt(bookId), Variable.withInt(ayahId)],
    ).get();
    if (rows.isEmpty) return null;
    final r = rows.first;
    return TafsirEntry(
      bookId: r.read<int>('book_id'),
      fromAyahId: r.read<int>('from_ayah_id'),
      toAyahId: r.read<int>('to_ayah_id'),
      text: r.read<String>('text'),
    );
  }

  // -------------------------------------------------------------------------
  // البحث
  // -------------------------------------------------------------------------

  Future<List<({int ayahId, String snippet})>> searchAyahs(
    String ftsQuery, {
    int limit = 50,
  }) async {
    final rows = await _db.customSelect(
      "SELECT rowid, snippet(ayahs_fts, 0, '‹', '›', '…', 24) AS s "
      'FROM ayahs_fts WHERE ayahs_fts MATCH ? ORDER BY rowid LIMIT ?',
      variables: [Variable.withString(ftsQuery), Variable.withInt(limit)],
    ).get();
    return [
      for (final r in rows)
        (
          ayahId: r.read<int>('rowid'),
          snippet: r.readNullable<String>('s') ?? '',
        ),
    ];
  }

  Future<List<({int tafsirId, String snippet})>> searchTafsir(
    String ftsQuery, {
    int limit = 30,
  }) async {
    final rows = await _db.customSelect(
      "SELECT rowid, snippet(tafsir_fts, 0, '‹', '›', '…', 20) AS s "
      'FROM tafsir_fts WHERE tafsir_fts MATCH ? LIMIT ?',
      variables: [Variable.withString(ftsQuery), Variable.withInt(limit)],
    ).get();
    return [
      for (final r in rows)
        (
          tafsirId: r.read<int>('rowid'),
          snippet: r.readNullable<String>('s') ?? '',
        ),
    ];
  }

  Future<TafsirEntry?> tafsirById(int id) async {
    final rows = await _db.customSelect(
      'SELECT * FROM tafsirs WHERE id = ?',
      variables: [Variable.withInt(id)],
    ).get();
    if (rows.isEmpty) return null;
    final r = rows.first;
    return TafsirEntry(
      bookId: r.read<int>('book_id'),
      fromAyahId: r.read<int>('from_ayah_id'),
      toAyahId: r.read<int>('to_ayah_id'),
      text: r.read<String>('text'),
    );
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
