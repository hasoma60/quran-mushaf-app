/// تحويل الأرقام إلى الأرقام العربية المشرقية (٠١٢٣٤٥٦٧٨٩).
library;

const _digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

String toArabicDigits(Object number) {
  final s = number.toString();
  final buffer = StringBuffer();
  for (final code in s.codeUnits) {
    if (code >= 0x30 && code <= 0x39) {
      buffer.write(_digits[code - 0x30]);
    } else {
      buffer.write(String.fromCharCode(code));
    }
  }
  return buffer.toString();
}
