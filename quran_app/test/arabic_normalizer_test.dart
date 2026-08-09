import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/arabic/arabic_digits.dart';
import 'package:quran_app/core/arabic/arabic_normalizer.dart';

/// يتحقق أن توحيد النص في Dart مطابق تمامًا لتوحيد Python في خط الأنابيب —
/// الحالات الذهبية مولدة من build_quran_db.py نفسه.
void main() {
  test('golden normalization matches the pipeline', () {
    final file = File('test/normalization_golden.json');
    expect(file.existsSync(), isTrue,
        reason: 'شغّل tool/prepare_data/build_quran_db.py أولًا');
    final cases =
        (jsonDecode(file.readAsStringSync()) as List).cast<Map<String, dynamic>>();
    expect(cases, isNotEmpty);
    for (final c in cases) {
      expect(
        normalizeArabic(c['input'] as String),
        c['normalized'] as String,
        reason: 'input: ${c['input']}',
      );
    }
  });

  test('search-style queries match uthmani forms', () {
    expect(normalizeArabic('ٱلرَّحْمَـٰنِ'), 'الرحمن');
    expect(normalizeArabic('إِذَا ٱلسَّمَآءُ ٱنشَقَّتْ'), 'اذا السماء انشقت');
    expect(normalizeArabic('يَـٰٓأَيُّهَا'), 'يايها');
  });

  test('arabic digits conversion', () {
    expect(toArabicDigits(589), '٥٨٩');
    expect(toArabicDigits('صفحة 12'), 'صفحة ١٢');
  });
}
