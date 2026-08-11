import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/db/azkar_db.dart';
import '../../core/settings/settings_providers.dart';

/// جدولة تذكير أذكار الصباح والمساء (إشعارات محلية يومية).
///
/// خدمة ساكنة بلا ref: تُهيّأ في main قبل تشغيل التطبيق، وتقرأ الإعدادات
/// من prefs مباشرة عند كل مزامنة. نمط alarmClock يضمن وصول التنبيه في
/// وقته (لا تجميع ولا تأجيل في وضع السكون) دون الحاجة لإذن المنبهات
/// الدقيقة — تحقق ميداني: inexact أجّل التسليم حتى ساعة كاملة.
class AzkarReminders {
  AzkarReminders._();

  static const morningId = 1001;
  static const eveningId = 1002;

  static const _androidDetails = AndroidNotificationDetails(
    'azkar_reminders',
    'تذكير الأذكار',
    channelDescription: 'تنبيه يومي بأذكار الصباح والمساء',
    importance: Importance.high,
    priority: Priority.high,
  );

  static final _plugin = FlutterLocalNotificationsPlugin();

  /// يُستدعى في main قبل runApp. يعيد حمولة الإشعار إن كان التطبيق
  /// قد فُتح بنقرة إشعار (تشغيل بارد)، وإلا null.
  static Future<String?> init(void Function(String payload) onTap) async {
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      // تبقى UTC — تنحرف الأوقات لكن لا ينهار التطبيق.
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload != null && payload.isNotEmpty) onTap(payload);
      },
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      return launch!.notificationResponse?.payload;
    }
    return null;
  }

  /// إذن الإشعارات (أندرويد ١٣+) — يعيد true إذا مُنح أو لم يكن مطلوبًا.
  static Future<bool> requestPermission() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? true;
  }

  /// يعيد جدولة/إلغاء التذكيرين حسب الإعدادات الحالية في prefs.
  /// يُستدعى بعد كل تغيير في الإعدادات وعند كل إقلاع (يعالج الإيقاف الإجباري).
  static Future<void> sync(SharedPreferences prefs, AzkarDb azkarDb) async {
    final morningOn = prefs.getBool(AzkarReminderKeys.morningOn) ?? false;
    final eveningOn = prefs.getBool(AzkarReminderKeys.eveningOn) ?? false;
    final morningMin = prefs.getInt(AzkarReminderKeys.morningMin) ??
        AzkarReminderKeys.morningDefault;
    final eveningMin = prefs.getInt(AzkarReminderKeys.eveningMin) ??
        AzkarReminderKeys.eveningDefault;

    // باب «أذكار الصباح والمساء» واحد في حصن المسلم — كلا التذكيرين يفتحانه.
    final morningChapter = await azkarDb.chapterIdByNameLike('%الصباح%');
    final eveningChapter =
        await azkarDb.chapterIdByNameLike('%المساء%') ?? morningChapter;

    await _syncOne(
      id: morningId,
      enabled: morningOn,
      minutes: morningMin,
      title: 'أذكار الصباح',
      body: '«فاذكروني أذكركم» — حان وقت أذكار الصباح',
      chapterId: morningChapter,
    );
    await _syncOne(
      id: eveningId,
      enabled: eveningOn,
      minutes: eveningMin,
      title: 'أذكار المساء',
      body: 'حان وقت أذكار المساء، لا تنسَ وردك اليومي',
      chapterId: eveningChapter,
    );
  }

  static Future<void> _syncOne({
    required int id,
    required bool enabled,
    required int minutes,
    required String title,
    required String body,
    required int? chapterId,
  }) async {
    if (!enabled) {
      await _plugin.cancel(id: id);
      return;
    }
    Future<void> schedule(AndroidScheduleMode mode) => _plugin.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: _nextInstanceOf(minutes),
          notificationDetails:
              const NotificationDetails(android: _androidDetails),
          androidScheduleMode: mode,
          matchDateTimeComponents: DateTimeComponents.time,
          payload: chapterId == null ? '' : 'azkar:$chapterId',
        );
    try {
      await schedule(AndroidScheduleMode.alarmClock);
    } catch (_) {
      // جهاز يرفض المنبه الدقيق رغم USE_EXACT_ALARM — تذكير تقريبي
      // (قد يتأخر) أفضل من لا شيء، ولا نُسقط بقية المزامنة.
      try {
        await schedule(AndroidScheduleMode.inexactAllowWhileIdle);
      } catch (_) {}
    }
  }

  /// أقرب موعد قادم للساعة المعطاة (دقائق منذ منتصف الليل) بتوقيت الجهاز.
  static tz.TZDateTime _nextInstanceOf(int minutes) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      minutes ~/ 60,
      minutes % 60,
    );
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }
}
