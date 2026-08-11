import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/arabic/arabic_normalizer.dart';
import '../../core/db/db_providers.dart';
import '../../core/db/models.dart';
import '../azkar/azkar_providers.dart';

/// نتائج البحث الشامل.
class SearchResults {
  const SearchResults({
    this.ayahs = const [],
    this.surahs = const [],
    this.tafsir = const [],
    this.notes = const [],
    this.azkar = const [],
    this.pageJump,
  });

  final List<({AyahMeta ayah, String snippet})> ayahs;
  final List<Surah> surahs;
  final List<({TafsirEntry entry, String bookName, String snippet})> tafsir;
  final List<({int noteId, int ayahId, String body})> notes;

  /// مطابقات الأذكار: snippet فارغ يعني مطابقة اسم الباب نفسه.
  final List<({int chapterId, String chapterName, String snippet})> azkar;
  final int? pageJump;

  bool get isEmpty =>
      ayahs.isEmpty &&
      surahs.isEmpty &&
      tafsir.isEmpty &&
      notes.isEmpty &&
      azkar.isEmpty &&
      pageJump == null;
}

/// يبني استعلام FTS5 من نص المستخدم: كلمات AND مع بادئة للكلمة الأخيرة.
String buildFtsQuery(String normalized) {
  final tokens = normalized
      .split(' ')
      .where((t) => t.isNotEmpty)
      .map((t) => '"$t"')
      .toList();
  if (tokens.isEmpty) return '';
  final last = tokens.removeLast();
  tokens.add('$last*');
  return tokens.join(' ');
}

class SearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void set(String value) => state = value;
}

final searchQueryProvider =
    NotifierProvider<SearchQueryNotifier, String>(SearchQueryNotifier.new);

final searchResultsProvider = FutureProvider<SearchResults>((ref) async {
  final raw = ref.watch(searchQueryProvider).trim();
  if (raw.length < 2) return const SearchResults();

  final db = ref.watch(quranDbProvider);
  final userDb = ref.watch(userDbProvider);
  final normalized = normalizeArabic(raw);
  final fts = buildFtsQuery(normalized);
  if (fts.isEmpty) return const SearchResults();

  // انتقال مباشر لرقم صفحة.
  final west = raw.replaceAllMapped(
      RegExp('[٠-٩]'), (m) => '${m.group(0)!.codeUnitAt(0) - 0x0660}');
  final pageNum = int.tryParse(west);
  final pageJump =
      (pageNum != null && pageNum >= 1 && pageNum <= 604) ? pageNum : null;

  final surahsAll = await db.allSurahs();
  final surahMatches = [
    for (final s in surahsAll)
      if (normalizeArabic(s.nameAr).contains(normalized) ||
          normalizeArabic('سورة ${s.nameAr}').contains(normalized))
        s,
  ];

  final ayahHits = await db.searchAyahs(fts, limit: 60);
  final ayahs = <({AyahMeta ayah, String snippet})>[];
  for (final hit in ayahHits) {
    final meta = await db.ayahById(hit.ayahId);
    if (meta != null) ayahs.add((ayah: meta, snippet: hit.snippet));
  }

  final books = await db.tafsirBooks();
  final bookNames = {for (final b in books) b.id: b.nameAr};
  final tafsirHits = await db.searchTafsir(fts, limit: 20);
  final tafsir = <({TafsirEntry entry, String bookName, String snippet})>[];
  for (final hit in tafsirHits) {
    final entry = await db.tafsirById(hit.tafsirId);
    if (entry != null) {
      tafsir.add((
        entry: entry,
        bookName: bookNames[entry.bookId] ?? '',
        snippet: hit.snippet,
      ));
    }
  }

  final noteRows = await userDb.searchNotes(raw);
  final notes = [
    for (final n in noteRows) (noteId: n.id, ayahId: n.ayahId, body: n.body),
  ];

  // الأذكار: مطابقة أسماء الأبواب أولًا ثم نص الأذكار (FTS)، بلا تكرار.
  final azkarDb = ref.watch(azkarDbProvider);
  final azkarChapters = await azkarDb.allChapters();
  final chapterNames = {for (final c in azkarChapters) c.id: c.name};
  final azkar = <({int chapterId, String chapterName, String snippet})>[];
  final seenChapters = <int>{};
  for (final c in azkarChapters) {
    if (normalizeArabic(c.name).contains(normalized)) {
      azkar.add((chapterId: c.id, chapterName: c.name, snippet: ''));
      seenChapters.add(c.id);
    }
  }
  final azkarHits = await azkarDb.searchAzkar(fts, limit: 15);
  for (final hit in azkarHits) {
    if (seenChapters.add(hit.chapterId)) {
      azkar.add((
        chapterId: hit.chapterId,
        chapterName: chapterNames[hit.chapterId] ?? '',
        snippet: hit.snippet,
      ));
    }
  }

  return SearchResults(
    ayahs: ayahs,
    surahs: surahMatches,
    tafsir: tafsir,
    notes: notes,
    azkar: azkar,
    pageJump: pageJump,
  );
});
