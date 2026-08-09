/// توحيد النص العربي للبحث: إزالة التشكيل وعلامات الضبط وتوحيد أشكال الحروف.
///
/// يجب أن يبقى هذا الملف مطابقًا تمامًا لدالة normalize_ar في
/// tool/prepare_data/build_quran_db.py — أي تعديل هنا يستلزم إعادة بناء
/// قاعدة البيانات، وتحرسه اختبارات test/arabic_normalizer_test.dart
/// المبنية على normalization_golden.json.
library;

final _stripPattern = RegExp(
  '[\u0610-\u061A\u0640\u064B-\u065F\u0670\u06D6-\u06ED\u08D3-\u08FF]',
);

const _fold = <String, String>{
  'أ': 'ا',
  'إ': 'ا',
  'آ': 'ا',
  'ٱ': 'ا',
  'ى': 'ي',
  'ئ': 'ي',
  'ؤ': 'و',
  'ة': 'ه',
};

String normalizeArabic(String text) {
  if (text.isEmpty) return '';
  final stripped = text.replaceAll(_stripPattern, '');
  final buffer = StringBuffer();
  for (final rune in stripped.runes) {
    final ch = String.fromCharCode(rune);
    buffer.write(_fold[ch] ?? ch);
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}
