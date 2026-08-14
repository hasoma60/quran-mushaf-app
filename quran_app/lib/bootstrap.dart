import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// إصدار بيانات القرآن المضمنة — يُرفع عند إعادة بناء quran.db لإعادة النسخ.
/// تنبيه: رفعه يعيد فك ضغط ٥٦ م.ب لكل مستخدم — لا يُرفع إلا عند تغيير فعلي.
const quranDataVersion = 3;

/// إصدار بيانات الأذكار المضمنة (حصن المسلم) — مستقل عن إصدار القرآن.
const azkarDataVersion = 1;

/// ينسخ قاعدة بيانات مضغوطة من الأصول إلى مجلد التطبيق في أول تشغيل
/// (أو عند تغيّر [version])، ويعيد مسار الملف الجاهز للفتح.
Future<File> ensureBundledDatabase({
  required String asset,
  required String name,
  required int version,
}) async {
  final support = await getApplicationSupportDirectory();
  final dbFile = File(p.join(support.path, name));
  final versionFile = File(p.join(support.path, '$name.version'));

  final currentVersion = await versionFile.exists()
      ? int.tryParse(await versionFile.readAsString()) ?? 0
      : 0;

  if (await dbFile.exists() && currentVersion == version) {
    return dbFile;
  }

  final bytes = await rootBundle.load(asset);
  final unzipped = await compute(
    _gunzip,
    bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
  );
  await dbFile.writeAsBytes(unzipped, flush: true);
  await versionFile.writeAsString('$version', flush: true);
  return dbFile;
}

/// قاعدة بيانات القرآن (تحافظ على أسماء الملفات القديمة نفسها).
Future<File> ensureQuranDatabase() => ensureBundledDatabase(
      asset: 'assets/db/quran.db.gz',
      name: 'quran.db',
      version: quranDataVersion,
    );

/// قاعدة بيانات الأذكار.
Future<File> ensureAzkarDatabase() => ensureBundledDatabase(
      asset: 'assets/db/azkar.db.gz',
      name: 'azkar.db',
      version: azkarDataVersion,
    );

List<int> _gunzip(Uint8List data) => gzip.decode(data);

/// مسار قاعدة بيانات المستخدم (علامات/ملاحظات) — تُنشأ عند أول فتح.
Future<File> userDatabaseFile() async {
  final support = await getApplicationSupportDirectory();
  return File(p.join(support.path, 'user.db'));
}
