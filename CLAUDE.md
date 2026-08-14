# Arabic Quran App — مصحف (S25 Ultra)

Arabic-only Quran mobile app (Flutter, Android). Mushaf page matches the classic
Madani style reference (page 589 = سورة الانشقاق benchmark). Fully offline.

## Layout

- `quran_app/` — the Flutter app (Flutter 3.44.9, Dart 3.12, minSdk 26)
- `quran_app/tool/prepare_data/build_quran_db.py` — Python data pipeline
  (idempotent, HTTP-cached in `cache/`, outputs to `output/`)
- `quran_app/tool/prepare_data/build_azkar_db.py` — sibling pipeline for
  azkar.db (imports fetch/normalize_ar from build_quran_db; deploy is a
  MANUAL copy: `output/azkar.db.gz` → `assets/db/`)
- Plan files: `i-need-you-to-golden-castle.md` (v1.0/1.1),
  `please-understand-app-fully-glowing-llama.md` (azkar section)

## Data sources (all public, no auth)

- `api.quran.com/api/v4` — QPC Hafs word-by-word (`text_qpc_hafs`), V2 glyphs
  (`code_v2`), 15-line `line_number`, page/juz/hizb/rub/sajdah, chapters,
  tafsirs الميسر (id 16) + ابن كثير (id 14) via `/tafsirs/{id}/by_chapter/{c}`
  (grouped entries: text listed at first ayah of group → pipeline carries
  forward within surah)
- `quran.ksu.edu.sa` (Ayat/KSU) — word meanings معاني الكلمات (مخلوف):
  `interface.php?ui=pc&do=tarjama&tafsir=ar_ma3any&b_sura=S&b_aya=1&e_sura=S+1&e_aya=1`
  → per-ayah `<br>`-separated `phrase : meaning` pairs (3655 ayahs glossed)
- `github.com/mustafa0x/qpc-fonts` — `various/UthmanicHafs1 Ver09.otf` (bundled),
  `mushaf-v2/QCF2{page:03d}.ttf` × 604 (198MB, staged in output/fonts/qpc_v2,
  for mushaf mode / full flavor)
- QUL (qul.tarteel.ai) requires login for downloads — NOT used.
- `github.com/rn0x/Adhkar-json` (archived, no license restrictions) — complete
  حصن المسلم: 132 chapters / 267 azkar with repeat counts, takhrij inline in
  text. Audio fields ignored (~150MB pack — deferred). hisnmuslim.com API is
  the same content but 403-prone; muslimKit/azkar-db are subsets.

## quran.db schema (bundled gzipped, 12.2MB → 37.9MB)

surahs / juzs / ayahs(text_plain normalized) / words(text_hafs, text_v2,
line15, is_ayah_marker) / mushaf_lines / word_glosses(phrase_plain) /
tafsir_books / tafsirs(from_ayah_id..to_ayah_id) / ayahs_fts + tafsir_fts (FTS5)

Validation report: 114/6236/604/30, 83,665 words, both tafsirs cover 6236 ayahs.

## azkar.db schema (separate bundled DB, 85KB gz → 312KB)

azkar_chapters(id, name, sort) / azkar_items(id, chapter_id, sort, text,
text_plain, count) / azkar_fts (plain FTS5, NOT content='' — snippet() needs
stored text). Own version sentinel (`azkarDataVersion` in bootstrap.dart) so
quran.db is never re-extracted for azkar updates. Validation:
`output/azkar_report.txt`. Morning+evening azkar are ONE chapter (id 1,
«أذكار الصباح والمساء») — both reminders open it.

## Critical invariants

- `lib/core/arabic/arabic_normalizer.dart` MUST equal `normalize_ar()` in the
  pipeline. Guarded by `test/normalization_golden.json` (regenerate via pipeline).
- Strip regex uses explicit `\uXXXX` escapes — literal Arabic char ranges
  accidentally cover digits/letters (bug fixed twice; don't reintroduce).
- Riverpod 3: no StateProvider (legacy), no riverpod codegen (conflicts with
  drift_dev analyzer). Hand-written Notifiers.
- Enum members can't be named `index` (conflicts with Enum.index).
- Ayah markers rendered as `۝` (U+06DD) + Arabic-Indic digits in Hafs font.
- Word tap hit-testing: single Text.rich per run + RenderParagraph
  getPositionForOffset + binary search over char ranges (no per-word widgets).
- `UserDb` now has `schemaVersion => 2` WITH a `MigrationStrategy` — any new
  table needs a version bump + `onUpgrade` branch or existing installs crash.
- Azkar reminders MUST use `AndroidScheduleMode.alarmClock` +
  `USE_EXACT_ALARM` (auto-granted): device-tested that inexact modes batch
  the notification up to 1h late; plugin throws `exact_alarms_not_permitted`
  for alarmClock without the permission (code falls back to inexact).
- flutter_local_notifications 22.x: all-named-args API
  (`initialize(settings: ...)`, `zonedSchedule(id: ...)`, `cancel(id: ...)`),
  needs core library desugaring (build.gradle.kts) + Gson proguard keeps
  (release R8), boot receiver re-registers after reboot/update.

## Status — v1.1 (print-glyph adaptive mode, device-verified 2026-08-11)

All features verified on emulator: adaptive reader (page 589 matches reference),
exact mushaf mode (QCF2 fonts, v2page pairing, print-identical line breaks),
word meanings popup, ayah sheet, tafsir (2 books), bookmarks/notes, search
(FTS + page jump), audio (الحصري streamed, mini player, background service),
themes/font slider/khatmah, release APK boots post-R8.

v1.1: adaptive mode now renders words with the print's own QCF2 page-font
glyphs by default (نمط خط الآيات: «خط المصحف المطبوع», toggleable back to
حفص الرقمي in settings). Per-word fontFamily = QCF_P{v2page} inside one
Text.rich; ornate ayah rosettes (digits included) come from the glyphs, so
useDrawnMarkers is off in that path; QCF codepoints are Presentation-Forms
range (bidi AL) so RTL flow/justify works; separators are root-styled spans
(page fonts may lack the space glyph). Fonts preloaded via
pageGlyphFontsProvider (falls back to Hafs if a font file is missing).
Print-glyph size compensated ×1.18, lineHeight 1.7. White theme markers now
red (0xFFC62828) to match modern print mushafs.

Rasm verified: tool/prepare_data/verify_rasm.py cross-checks all 77,430 words
vs Tanzil at skeleton level — zero real differences (3 known encoding-
convention flags: 11:13, 12:39/41, 37:130 segmentation; displayed text matches
the Madani print in all).

## Status — v1.2 (أذكار section, emulator-verified 2026-08-11)

Full Hisn al-Muslim section in `lib/features/azkar/`: chapters list as a 4th
IndexScreen tab (quick-action cards السبحة/المفضلة/التذكير + filter + favorite
stars via new `azkar_favorites` table, UserDb v2 migration), per-dhikr reader
(PageView, tap-anywhere counter with remaining count in Arabic-Indic digits,
«الذكر ن من م» header, countLabel («ثلاث مرات»...), auto-advance toggle,
haptics, copy/share, «تقبّل الله» completion + إعادة, long-press counter
resets item), favorites screen, standalone tasbih (progress-ring CustomPaint,
٣٣/١٠٠/بلا حد presets, count persists in ReadingState KV with 500ms debounce),
daily reminders (flutter_local_notifications 22.3.0 + timezone/flutter_timezone,
alarmClock mode, ids 1001/1002, sync() on every launch + settings change,
payload `azkar:<chapterId>` → rootNavigatorKey push — warm AND cold tap
verified), azkar section in global search (FTS + chapter-name matches),
reminders entry in settings sheet. Dhikr text uses kHafsFont + fontSizeProvider
× 0.8.

Device-verified on emulator-5554: v1.1.0→v1.2 upgrade keeps bookmarks (schema
migration), notification fires at 06:00 sharp (clock-jump test), daily repeat
re-registers with dead process, tasbih count survives kill+reinstall, all
themes, release R8 build.

Release: `release/Mushaf-S25Ultra.apk` (arm64-v8a, ~164MB, everything bundled).
Remaining ideas (not started): azkar audio (rn0x pack ~150MB, downloadable),
word-level audio segments, lite flavor with downloadable font pack, Play Store
prep (re-verify KFGQPC licenses first; USE_EXACT_ALARM is Play-restricted to
alarm-type features — azkar reminder qualifies but document it), notes FTS
table (currently LIKE search), highlight visibility check during playback on
real device.

## Workflow

- GitHub: `https://github.com/hasoma60/quran-mushaf-app` (public, origin, gh
  account hasoma60). History was rewritten 2026-08-14 with git-filter-repo to
  strip release APKs (>100MB blobs, GitHub hard limit) — release APKs are now
  gitignored (`release/*.apk`) and distributed as GitHub Release assets
  (v1.2.0 = Mushaf-S25Ultra arm64 APK, 169MB; releases allow up to 2GB).
  Pre-rewrite backup: `C:\Users\ho320\quran-repo-backup-pre-rewrite.bundle`
  (delete once confident).
- Feature branches; currently `feature/foundation`. Commit identity:
  Hossam <hossam.ahmed.amir@gmail.com>.
- Emulator: `S23Ultra_API_34` (emulator-5554). adb at
  `%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe`.
- Visual iteration loop: build debug APK → adb install → screencap →
  compare with user's reference screenshot → refine until satisfied.
