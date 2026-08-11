import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/azkar/azkar_utils.dart';

void main() {
  group('countLabel', () {
    test('الصيغ الخاصة', () {
      expect(countLabel(1), 'مرة واحدة');
      expect(countLabel(2), 'مرتان');
      expect(countLabel(3), 'ثلاث مرات');
      expect(countLabel(4), 'أربع مرات');
      expect(countLabel(7), 'سبع مرات');
      expect(countLabel(10), 'عشر مرات');
      expect(countLabel(33), 'ثلاثًا وثلاثين مرة');
      expect(countLabel(100), 'مئة مرة');
    });

    test('الصيغة العامة بأرقام عربية', () {
      expect(countLabel(21), '٢١ مرة');
      expect(countLabel(5), '٥ مرة');
    });
  });

  group('formatReminderTime', () {
    test('صباحًا ومساءً', () {
      expect(formatReminderTime(360), '٦:٠٠ ص');
      expect(formatReminderTime(1020), '٥:٠٠ م');
      expect(formatReminderTime(0), '١٢:٠٠ ص');
      expect(formatReminderTime(720), '١٢:٠٠ م');
      expect(formatReminderTime(725), '١٢:٠٥ م');
    });
  });

  group('parseAzkarPayload', () {
    test('حمولة صحيحة', () {
      expect(parseAzkarPayload('azkar:27'), 27);
      expect(parseAzkarPayload('azkar:1'), 1);
    });

    test('حمولة غير صالحة', () {
      expect(parseAzkarPayload(''), isNull);
      expect(parseAzkarPayload('azkar:'), isNull);
      expect(parseAzkarPayload('azkar:abc'), isNull);
      expect(parseAzkarPayload('other:5'), isNull);
    });
  });
}
