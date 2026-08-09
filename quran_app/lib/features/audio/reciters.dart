/// القراء المتاحون — ملفات آية-بآية من everyayah.com (متاحة للجميع).
library;

class Reciter {
  const Reciter({required this.id, required this.nameAr, required this.folder});

  final String id;
  final String nameAr;

  /// اسم المجلد على everyayah.com.
  final String folder;

  /// رابط ملف آية: السورة ٣ خانات + الآية ٣ خانات.
  String ayahUrl(int surah, int ayah) {
    final s = surah.toString().padLeft(3, '0');
    final a = ayah.toString().padLeft(3, '0');
    return 'https://everyayah.com/data/$folder/$s$a.mp3';
  }

  String ayahFileName(int surah, int ayah) {
    final s = surah.toString().padLeft(3, '0');
    final a = ayah.toString().padLeft(3, '0');
    return '$s$a.mp3';
  }
}

const reciters = [
  Reciter(
    id: 'husary',
    nameAr: 'محمود خليل الحصري',
    folder: 'Husary_128kbps',
  ),
  Reciter(
    id: 'minshawy',
    nameAr: 'محمد صديق المنشاوي',
    folder: 'Minshawy_Murattal_128kbps',
  ),
  Reciter(
    id: 'abdulbasit',
    nameAr: 'عبد الباسط عبد الصمد',
    folder: 'Abdul_Basit_Murattal_192kbps',
  ),
  Reciter(
    id: 'alafasy',
    nameAr: 'مشاري راشد العفاسي',
    folder: 'Alafasy_128kbps',
  ),
  Reciter(
    id: 'muaiqly',
    nameAr: 'ماهر المعيقلي',
    folder: 'MaherAlMuaiqly128kbps',
  ),
  Reciter(
    id: 'sudais',
    nameAr: 'عبد الرحمن السديس',
    folder: 'Abdurrahmaan_As-Sudais_192kbps',
  ),
];

Reciter reciterById(String id) =>
    reciters.firstWhere((r) => r.id == id, orElse: () => reciters.first);
