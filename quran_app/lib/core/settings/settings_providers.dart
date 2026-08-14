import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/mushaf_theme.dart';

/// يُهيّأ في main قبل تشغيل التطبيق.
final sharedPrefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('overridden in main'),
);

/// حجم خط الآيات في وضع القراءة المتكيفة.
class FontSizeNotifier extends Notifier<double> {
  static const _key = 'fontSize';
  static const min = 20.0;
  static const max = 44.0;

  @override
  double build() =>
      ref.read(sharedPrefsProvider).getDouble(_key) ?? 30.0;

  void set(double value) {
    state = value.clamp(min, max);
    ref.read(sharedPrefsProvider).setDouble(_key, state);
  }
}

final fontSizeProvider =
    NotifierProvider<FontSizeNotifier, double>(FontSizeNotifier.new);

/// سمة العرض الحالية.
class ThemeNotifier extends Notifier<MushafTheme> {
  static const _key = 'themeId';

  @override
  MushafTheme build() => MushafTheme.byId(
      ref.read(sharedPrefsProvider).getString(_key) ?? 'mushaf');

  void set(MushafTheme theme) {
    state = theme;
    ref.read(sharedPrefsProvider).setString(_key, theme.id);
  }
}

final mushafThemeProvider =
    NotifierProvider<ThemeNotifier, MushafTheme>(ThemeNotifier.new);

/// وضع عرض الصفحة: متكيف (خط قابل للتكبير) أو مصحف مطابق (١٥ سطرًا).
enum ReaderMode { adaptive, mushaf }

class ReaderModeNotifier extends Notifier<ReaderMode> {
  static const _key = 'readerMode';

  @override
  ReaderMode build() =>
      ref.read(sharedPrefsProvider).getString(_key) == 'mushaf'
          ? ReaderMode.mushaf
          : ReaderMode.adaptive;

  void set(ReaderMode mode) {
    state = mode;
    ref.read(sharedPrefsProvider).setString(_key, mode.name);
  }
}

final readerModeProvider =
    NotifierProvider<ReaderModeNotifier, ReaderMode>(ReaderModeNotifier.new);

/// خط النص القرآني في وضع القراءة المتكيفة:
/// [print] حروف خط المصحف المطبوع نفسها (خط عثمان طه، خطوط صفحات مجمع
/// الملك فهد) — [hafs] خط حفص الرقمي العام.
enum QuranFontStyle { print, hafs }

class QuranFontStyleNotifier extends Notifier<QuranFontStyle> {
  static const _key = 'quranFontStyle';

  @override
  QuranFontStyle build() =>
      ref.read(sharedPrefsProvider).getString(_key) == 'hafs'
          ? QuranFontStyle.hafs
          : QuranFontStyle.print;

  void set(QuranFontStyle style) {
    state = style;
    ref.read(sharedPrefsProvider).setString(_key, style.name);
  }
}

final quranFontStyleProvider =
    NotifierProvider<QuranFontStyleNotifier, QuranFontStyle>(
        QuranFontStyleNotifier.new);

/// تمييز الكلمات التي لها شرح بلون مختلف.
class HighlightGlossedNotifier extends Notifier<bool> {
  static const _key = 'highlightGlossed';

  @override
  bool build() => ref.read(sharedPrefsProvider).getBool(_key) ?? true;

  void set(bool value) {
    state = value;
    ref.read(sharedPrefsProvider).setBool(_key, value);
  }
}

final highlightGlossedProvider =
    NotifierProvider<HighlightGlossedNotifier, bool>(
        HighlightGlossedNotifier.new);

/// إبقاء الشاشة مضاءة أثناء القراءة.
class KeepAwakeNotifier extends Notifier<bool> {
  static const _key = 'keepAwake';

  @override
  bool build() => ref.read(sharedPrefsProvider).getBool(_key) ?? false;

  void set(bool value) {
    state = value;
    ref.read(sharedPrefsProvider).setBool(_key, value);
  }
}

final keepAwakeProvider =
    NotifierProvider<KeepAwakeNotifier, bool>(KeepAwakeNotifier.new);

/// الانتقال التلقائي للذكر التالي عند اكتمال العدد.
class AzkarAutoAdvanceNotifier extends Notifier<bool> {
  static const _key = 'azkarAutoAdvance';

  @override
  bool build() => ref.read(sharedPrefsProvider).getBool(_key) ?? true;

  void set(bool value) {
    state = value;
    ref.read(sharedPrefsProvider).setBool(_key, value);
  }
}

final azkarAutoAdvanceProvider =
    NotifierProvider<AzkarAutoAdvanceNotifier, bool>(
        AzkarAutoAdvanceNotifier.new);

/// اهتزاز السبحة وعدّاد الأذكار عند كل لمسة.
class TasbihVibrateNotifier extends Notifier<bool> {
  static const _key = 'tasbihVibrate';

  @override
  bool build() => ref.read(sharedPrefsProvider).getBool(_key) ?? true;

  void set(bool value) {
    state = value;
    ref.read(sharedPrefsProvider).setBool(_key, value);
  }
}

final tasbihVibrateProvider =
    NotifierProvider<TasbihVibrateNotifier, bool>(TasbihVibrateNotifier.new);

/// إعدادات تذكير الأذكار — المفاتيح عامة لتقرأها خدمة الجدولة من prefs مباشرة.
class AzkarReminderKeys {
  static const morningOn = 'morningReminderOn';
  static const morningMin = 'morningReminderMin';
  static const eveningOn = 'eveningReminderOn';
  static const eveningMin = 'eveningReminderMin';

  /// ٦:٠٠ ص و٥:٠٠ م افتراضيًا (بالدقائق منذ منتصف الليل).
  static const morningDefault = 360;
  static const eveningDefault = 1020;
}

/// تفعيل تذكير أذكار الصباح.
class MorningReminderEnabledNotifier extends Notifier<bool> {
  @override
  bool build() =>
      ref.read(sharedPrefsProvider).getBool(AzkarReminderKeys.morningOn) ??
      false;

  void set(bool value) {
    state = value;
    ref.read(sharedPrefsProvider).setBool(AzkarReminderKeys.morningOn, value);
  }
}

final morningReminderEnabledProvider =
    NotifierProvider<MorningReminderEnabledNotifier, bool>(
        MorningReminderEnabledNotifier.new);

/// وقت تذكير الصباح (دقائق منذ منتصف الليل).
class MorningReminderMinutesNotifier extends Notifier<int> {
  @override
  int build() =>
      ref.read(sharedPrefsProvider).getInt(AzkarReminderKeys.morningMin) ??
      AzkarReminderKeys.morningDefault;

  void set(int value) {
    state = value;
    ref.read(sharedPrefsProvider).setInt(AzkarReminderKeys.morningMin, value);
  }
}

final morningReminderMinutesProvider =
    NotifierProvider<MorningReminderMinutesNotifier, int>(
        MorningReminderMinutesNotifier.new);

/// تفعيل تذكير أذكار المساء.
class EveningReminderEnabledNotifier extends Notifier<bool> {
  @override
  bool build() =>
      ref.read(sharedPrefsProvider).getBool(AzkarReminderKeys.eveningOn) ??
      false;

  void set(bool value) {
    state = value;
    ref.read(sharedPrefsProvider).setBool(AzkarReminderKeys.eveningOn, value);
  }
}

final eveningReminderEnabledProvider =
    NotifierProvider<EveningReminderEnabledNotifier, bool>(
        EveningReminderEnabledNotifier.new);

/// وقت تذكير المساء (دقائق منذ منتصف الليل).
class EveningReminderMinutesNotifier extends Notifier<int> {
  @override
  int build() =>
      ref.read(sharedPrefsProvider).getInt(AzkarReminderKeys.eveningMin) ??
      AzkarReminderKeys.eveningDefault;

  void set(int value) {
    state = value;
    ref.read(sharedPrefsProvider).setInt(AzkarReminderKeys.eveningMin, value);
  }
}

final eveningReminderMinutesProvider =
    NotifierProvider<EveningReminderMinutesNotifier, int>(
        EveningReminderMinutesNotifier.new);
