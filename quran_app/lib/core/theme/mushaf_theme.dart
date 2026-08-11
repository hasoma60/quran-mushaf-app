import 'package:flutter/material.dart';

/// سمات عرض صفحة المصحف (خلفية الورق، لون النص، الإطارات...).
class MushafTheme {
  const MushafTheme({
    required this.id,
    required this.nameAr,
    required this.paper,
    required this.quranText,
    required this.marker,
    required this.chromeBar,
    required this.chromeText,
    required this.frame,
    required this.frameFill,
    required this.uiText,
    required this.highlight,
    required this.glossedText,
    required this.brightness,
  });

  final String id;
  final String nameAr;

  /// خلفية الصفحة (ورق المصحف).
  final Color paper;

  /// لون نص الآيات.
  final Color quranText;

  /// لون علامة رأس الآية (الرقم والزخرفة).
  final Color marker;

  /// شريطا الرأس والتذييل.
  final Color chromeBar;
  final Color chromeText;

  /// إطار اسم السورة.
  final Color frame;
  final Color frameFill;

  /// نصوص الواجهة العامة فوق الورق.
  final Color uiText;

  /// تظليل الآية (عند التشغيل الصوتي أو القفز من البحث).
  final Color highlight;

  /// لون الكلمات التي لها شرح في «كلمات القرآن» (اختياري من الإعدادات).
  final Color glossedText;

  final Brightness brightness;

  static const mushaf = MushafTheme(
    id: 'mushaf',
    nameAr: 'المصحف',
    paper: Color(0xFFFAF7F0),
    quranText: Color(0xFFB71C1C),
    marker: Color(0xFFB71C1C),
    chromeBar: Color(0xFF111111),
    chromeText: Color(0xFFFFFFFF),
    frame: Color(0xFF8A8A8A),
    frameFill: Color(0xFFEDEAE2),
    uiText: Color(0xFF1A1A1A),
    highlight: Color(0x33FFC107),
    glossedText: Color(0xFF0B5FA5),
    brightness: Brightness.light,
  );

  // نص أسود وشارات حمراء — كمصاحف الطباعة الحديثة (مرجع المستخدم).
  static const white = MushafTheme(
    id: 'white',
    nameAr: 'أبيض',
    paper: Color(0xFFFFFFFF),
    quranText: Color(0xFF111111),
    marker: Color(0xFFC62828),
    chromeBar: Color(0xFFF2F2F2),
    chromeText: Color(0xFF222222),
    frame: Color(0xFFC62828),
    frameFill: Color(0xFFF6F6F6),
    uiText: Color(0xFF111111),
    highlight: Color(0x33EF9A9A),
    glossedText: Color(0xFF0B5FA5),
    brightness: Brightness.light,
  );

  static const sepia = MushafTheme(
    id: 'sepia',
    nameAr: 'بُنّي',
    paper: Color(0xFFF4E8D0),
    quranText: Color(0xFF4E342E),
    marker: Color(0xFF9C6B1F),
    chromeBar: Color(0xFF3E2C1C),
    chromeText: Color(0xFFF4E8D0),
    frame: Color(0xFF9C6B1F),
    frameFill: Color(0xFFEBDCBF),
    uiText: Color(0xFF3E2C1C),
    highlight: Color(0x338D6E63),
    glossedText: Color(0xFF0F5E8C),
    brightness: Brightness.light,
  );

  static const night = MushafTheme(
    id: 'night',
    nameAr: 'ليلي',
    paper: Color(0xFF121212),
    quranText: Color(0xFFD7CCA1),
    marker: Color(0xFFBF8F30),
    chromeBar: Color(0xFF1E1E1E),
    chromeText: Color(0xFFD7CCA1),
    frame: Color(0xFF8A6D2F),
    frameFill: Color(0xFF1A1A16),
    uiText: Color(0xFFE0E0E0),
    highlight: Color(0x33FFD54F),
    glossedText: Color(0xFF64B5F6),
    brightness: Brightness.dark,
  );

  static const presets = [mushaf, white, sepia, night];

  static MushafTheme byId(String id) =>
      presets.firstWhere((t) => t.id == id, orElse: () => mushaf);
}
