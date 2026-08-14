/// أدوات نصية لقسم الأذكار.
library;

import '../../core/arabic/arabic_digits.dart';

/// صيغة عربية لعدد مرات التكرار المطلوبة.
String countLabel(int n) {
  switch (n) {
    case 1:
      return 'مرة واحدة';
    case 2:
      return 'مرتان';
    case 3:
      return 'ثلاث مرات';
    case 4:
      return 'أربع مرات';
    case 7:
      return 'سبع مرات';
    case 10:
      return 'عشر مرات';
    case 33:
      return 'ثلاثًا وثلاثين مرة';
    case 100:
      return 'مئة مرة';
    default:
      return '${toArabicDigits(n)} مرة';
  }
}

/// «٦:٠٠ ص» من دقائق منذ منتصف الليل.
String formatReminderTime(int minutes) {
  final h24 = (minutes ~/ 60) % 24;
  final m = minutes % 60;
  final period = h24 < 12 ? 'ص' : 'م';
  var h12 = h24 % 12;
  if (h12 == 0) h12 = 12;
  final mm = m.toString().padLeft(2, '0');
  return '${toArabicDigits(h12)}:${toArabicDigits(mm)} $period';
}

/// حمولة إشعار التذكير: `azkar:<chapterId>` — يعيد المعرف أو null.
int? parseAzkarPayload(String payload) {
  if (!payload.startsWith('azkar:')) return null;
  return int.tryParse(payload.substring('azkar:'.length));
}
