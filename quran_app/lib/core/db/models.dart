/// نماذج البيانات الأساسية المقروءة من quran.db.
library;

class Surah {
  const Surah({
    required this.id,
    required this.nameAr,
    required this.revelationPlace,
    required this.ayahCount,
    required this.startPage,
  });

  final int id;
  final String nameAr;
  final String revelationPlace;
  final int ayahCount;
  final int startPage;
}

class AyahMeta {
  const AyahMeta({
    required this.id,
    required this.surahId,
    required this.ayahNum,
    required this.page,
    required this.juz,
    required this.hizb,
    required this.rub,
    required this.textUthmani,
    this.sajdah,
  });

  final int id;
  final int surahId;
  final int ayahNum;
  final int page;
  final int juz;
  final int hizb;
  final int rub;
  final int? sajdah;
  final String textUthmani;
}

class PageWord {
  const PageWord({
    required this.id,
    required this.ayahId,
    required this.pos,
    required this.page,
    required this.textHafs,
    required this.isAyahMarker,
    this.v2page,
    this.line15,
    this.textV2,
    this.textUthmani,
  });

  final int id;
  final int ayahId;
  final int pos;

  /// صفحة التقسيم المعياري (وضع القراءة المتكيفة).
  final int page;

  /// صفحة طبعة ١٤٢١هـ (خطوط V2) — قد تختلف عن [page] عند حدود الصفحات.
  final int? v2page;
  final int? line15;
  final String textHafs;
  final String? textV2;
  final String? textUthmani;
  final bool isAyahMarker;
}

class MushafLine {
  const MushafLine({
    required this.page,
    required this.line,
    required this.lineType,
    required this.isCentered,
    this.firstWordId,
    this.lastWordId,
    this.surahId,
  });

  final int page;
  final int line;
  final String lineType;
  final bool isCentered;
  final int? firstWordId;
  final int? lastWordId;
  final int? surahId;
}

class WordGloss {
  const WordGloss({
    required this.ayahId,
    required this.seq,
    required this.phrase,
    required this.phrasePlain,
    required this.meaning,
  });

  final int ayahId;
  final int seq;
  final String phrase;
  final String phrasePlain;
  final String meaning;
}

class TafsirEntry {
  const TafsirEntry({
    required this.bookId,
    required this.fromAyahId,
    required this.toAyahId,
    required this.text,
  });

  final int bookId;
  final int fromAyahId;
  final int toAyahId;
  final String text;
}

/// باب من أبواب حصن المسلم (azkar.db).
class AzkarChapter {
  const AzkarChapter({
    required this.id,
    required this.name,
    required this.sort,
  });

  final int id;
  final String name;
  final int sort;
}

/// ذكر واحد داخل باب (azkar.db).
class AzkarItem {
  const AzkarItem({
    required this.id,
    required this.chapterId,
    required this.sort,
    required this.text,
    required this.count,
  });

  final int id;
  final int chapterId;
  final int sort;
  final String text;

  /// عدد مرات التكرار المطلوبة.
  final int count;
}

/// كل ما تحتاجه صفحة واحدة من المصحف للعرض.
class QuranPageData {
  const QuranPageData({
    required this.page,
    required this.words,
    required this.ayahs,
    required this.lines,
    required this.juz,
    required this.juzName,
    required this.hizb,
    required this.rub,
    required this.surahNames,
    this.glossedWordIds = const {},
  });

  final int page;
  final List<PageWord> words;
  final Map<int, AyahMeta> ayahs;
  final List<MushafLine> lines;
  final int juz;
  final String juzName;
  final int hizb;
  final int rub;

  /// أسماء السور الظاهرة في الصفحة مرتبة بترتيب المصحف.
  final List<Surah> surahNames;

  /// كلمات الصفحة التي لها شرح في «كلمات القرآن» — للتلوين والنقر الدقيق.
  final Set<int> glossedWordIds;
}
