# مصحف — Arabic Quran App

Arabic-only, fully offline Quran app for Android (Flutter). The mushaf page layout matches
the classic Madani print (QPC Hafs, 15-line pages).

## Features

- **قراءة تكيّفية** — adaptive reader rendering the print mushaf's own glyphs (Uthman Taha / QCF2 page fonts), with a digital Hafs fallback
- **المصحف المطبوع** — exact mushaf mode: print-identical line breaks across all 604 pages
- **معاني الكلمات** — tap any word for its gloss (مخلوف, 3,655 ayahs covered)
- **التفسير** — الميسر and ابن كثير, full-text searchable
- **الأذكار** — complete حصن المسلم (132 chapters): reader with tap counter, tasbih, favorites, exact-time daily reminders
- **البحث** — full-text search across ayahs, tafsir, and azkar, plus page/surah jump
- **الاستماع** — streamed recitation (الحصري) with background playback
- Bookmarks, notes, khatmah tracking, themes, adjustable font size

## Download

Grab the latest APK (arm64-v8a) from [Releases](../../releases) — everything is bundled, no internet required after install.

## Building

Requires Flutter 3.44+ / Dart 3.12, Android minSdk 26.

```
cd quran_app
flutter pub get
flutter build apk --release --target-platform android-arm64
```

The bundled databases (`quran.db`, `azkar.db`) are produced by the Python pipeline in
`quran_app/tool/prepare_data/` from public sources (quran.com API, Ayat/KSU word meanings,
qpc-fonts, Adhkar-json).

## Data & font credits

- Quran text, layout, and tafsir: [quran.com API](https://api.quran.com) (QPC Hafs)
- KFGQPC Uthmanic fonts via [qpc-fonts](https://github.com/mustafa0x/qpc-fonts)
- Word meanings: quran.ksu.edu.sa (Ayat)
- Azkar: [Adhkar-json](https://github.com/rn0x/Adhkar-json) (حصن المسلم)
