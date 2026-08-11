# Arabic Quran App — مصحف (S25 Ultra)

Arabic-only Quran mobile app (Flutter, Android). Mushaf page matches the classic
Madani style reference (page 589 = سورة الانشقاق benchmark). Fully offline.

## Layout

- `quran_app/` — the Flutter app (Flutter 3.44.9, Dart 3.12, minSdk 26)
- `quran_app/tool/prepare_data/build_quran_db.py` — Python data pipeline
  (idempotent, HTTP-cached in `cache/`, outputs to `output/`)
- Plan file: `C:\Users\ho320\.claude\plans\i-need-you-to-golden-castle.md`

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

## quran.db schema (bundled gzipped, 12.2MB → 37.9MB)

surahs / juzs / ayahs(text_plain normalized) / words(text_hafs, text_v2,
line15, is_ayah_marker) / mushaf_lines / word_glosses(phrase_plain) /
tafsir_books / tafsirs(from_ayah_id..to_ayah_id) / ayahs_fts + tafsir_fts (FTS5)

Validation report: 114/6236/604/30, 83,665 words, both tafsirs cover 6236 ayahs.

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

Release: `release/Mushaf-S25Ultra.apk` (arm64-v8a, ~164MB, everything bundled).
Remaining ideas (not started): word-level audio segments, lite flavor with
downloadable font pack, Play Store prep (re-verify KFGQPC licenses first),
notes FTS table (currently LIKE search), highlight visibility check during
playback on real device.

## Workflow

- Feature branches; currently `feature/foundation`. Commit identity:
  Hossam <hossam.ahmed.amir@gmail.com>.
- Emulator: `S23Ultra_API_34` (emulator-5554). adb at
  `%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe`.
- Visual iteration loop: build debug APK → adb install → screencap →
  compare with user's reference screenshot → refine until satisfied.
