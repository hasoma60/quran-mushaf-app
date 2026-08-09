import '../../../core/arabic/arabic_digits.dart';
import '../../../core/db/models.dart';

/// اسم عائلة خط حفص العثماني المضمن.
const kHafsFont = 'HafsUthmanic';

/// نص البسملة كما يُعرض أعلى السور.
const kBasmala = 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ';

/// مقاطع صفحة القراءة المتكيفة: نص متصل أو رأس سورة أو بسملة.
sealed class PageSegment {
  const PageSegment();
}

class SurahHeaderSegment extends PageSegment {
  const SurahHeaderSegment(this.surah, {required this.withBasmala});

  final Surah surah;
  final bool withBasmala;
}

/// مقطع نص متصل من الكلمات (قد يمتد عبر آيات عدة).
class TextRunSegment extends PageSegment {
  const TextRunSegment(this.words, this.displayTexts);

  final List<PageWord> words;

  /// النص المعروض لكل كلمة (علامة الآية تُركّب من ۝ + الرقم).
  final List<String> displayTexts;
}

/// يبني مقاطع الصفحة من بياناتها: يقسم النص عند بدايات السور.
List<PageSegment> buildPageSegments(QuranPageData data) {
  final segments = <PageSegment>[];
  var run = <PageWord>[];
  var texts = <String>[];

  void flushRun() {
    if (run.isNotEmpty) {
      segments.add(TextRunSegment(run, texts));
      run = <PageWord>[];
      texts = <String>[];
    }
  }

  for (final word in data.words) {
    // كلمات الصفحة المعيارية فقط (قد تتضمن البيانات كلمات صفحة V2 المجاورة).
    if (word.page != data.page) continue;
    final ayah = data.ayahs[word.ayahId];
    if (ayah == null) continue;
    final isSurahStart = ayah.ayahNum == 1 && word.pos == 1;
    if (isSurahStart) {
      flushRun();
      final surah = data.surahNames.firstWhere((s) => s.id == ayah.surahId);
      // لا بسملة للتوبة، والفاتحة بسملتها آية أولى مرقمة.
      final withBasmala = surah.id != 9 && surah.id != 1;
      segments.add(SurahHeaderSegment(surah, withBasmala: withBasmala));
    }
    run.add(word);
    if (word.isAyahMarker) {
      // رقم الآية فقط — الشارة المزخرفة تُرسم في QuranTextRun.
      texts.add(toArabicDigits(ayah.ayahNum));
    } else {
      texts.add(word.textHafs);
    }
  }
  flushRun();
  return segments;
}
