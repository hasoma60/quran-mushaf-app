import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

import 'app.dart';
import 'bootstrap.dart';
import 'core/db/azkar_db.dart';
import 'core/db/db_providers.dart';
import 'core/db/quran_db.dart';
import 'core/db/user_db.dart';
import 'core/settings/settings_providers.dart';
import 'features/azkar/azkar_providers.dart';
import 'features/azkar/azkar_reminders.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await JustAudioBackground.init(
    androidNotificationChannelId: 'dev.hossam.quran_app.audio',
    androidNotificationChannelName: 'تلاوة القرآن',
    androidNotificationOngoing: true,
  );

  // sqlite3 يحتاج مجلدًا مؤقتًا مسموحًا على أندرويد.
  sqlite3.tempDirectory = (await getTemporaryDirectory()).path;

  final prefs = await SharedPreferences.getInstance();
  final quranDbFile = await ensureQuranDatabase();
  final quranDb = QuranDb(quranDbFile);
  final userDb = UserDb(await userDatabaseFile());
  final azkarDb = AzkarDb(await ensureAzkarDatabase());

  // حمولة الإشعار إن فُتح التطبيق بنقرة تذكير (تشغيل بارد).
  final launchPayload = await AzkarReminders.init(openAzkarPayload);

  runApp(
    ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        quranDbProvider.overrideWithValue(quranDb),
        userDbProvider.overrideWithValue(userDb),
        azkarDbProvider.overrideWithValue(azkarDb),
      ],
      child: const QuranApp(),
    ),
  );

  // إعادة مزامنة جداول التذكير عند كل إقلاع (يعالج الإيقاف الإجباري والتحديث).
  // ignore: unawaited_futures
  AzkarReminders.sync(prefs, azkarDb);

  if (launchPayload != null) {
    WidgetsBinding.instance
        .addPostFrameCallback((_) => openAzkarPayload(launchPayload));
  }
}
