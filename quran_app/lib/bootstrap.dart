import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// إصدار بيانات القرآن المضمنة — يُرفع عند إعادة بناء quran.db لإعادة النسخ.
const quranDataVersion = 1;

/// ينسخ quran.db من الأصول (بصيغة gzip) إلى مجلد التطبيق في أول تشغيل.
///
/// يعيد مسار ملف قاعدة البيانات الجاهز للفتح.
Future<File> ensureQuranDatabase() async {
  final support = await getApplicationSupportDirectory();
  final dbFile = File(p.join(support.path, 'quran.db'));
  final versionFile = File(p.join(support.path, 'quran.db.version'));

  final currentVersion = await versionFile.exists()
      ? int.tryParse(await versionFile.readAsString()) ?? 0
      : 0;

  if (await dbFile.exists() && currentVersion == quranDataVersion) {
    return dbFile;
  }

  final bytes = await rootBundle.load('assets/db/quran.db.gz');
  final unzipped = await compute(
    _gunzip,
    bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
  );
  await dbFile.writeAsBytes(unzipped, flush: true);
  await versionFile.writeAsString('$quranDataVersion', flush: true);
  return dbFile;
}

List<int> _gunzip(Uint8List data) => gzip.decode(data);

/// مسار قاعدة بيانات المستخدم (علامات/ملاحظات) — تُنشأ عند أول فتح.
Future<File> userDatabaseFile() async {
  final support = await getApplicationSupportDirectory();
  return File(p.join(support.path, 'user.db'));
}
