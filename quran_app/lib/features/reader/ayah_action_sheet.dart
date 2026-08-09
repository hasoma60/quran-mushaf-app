import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/arabic/arabic_digits.dart';
import '../../core/db/db_providers.dart';
import '../../core/settings/settings_providers.dart';
import '../audio/audio_sheet.dart';
import '../notes/note_editor.dart';
import '../tafsir/tafsir_sheet.dart';
import 'adaptive/page_segments.dart';

/// ورقة إجراءات الآية: تفسير، علامة، ملاحظة، نسخ، مشاركة، صوت.
Future<void> showAyahActionSheet(
  BuildContext context,
  WidgetRef ref,
  int ayahId,
) async {
  final theme = ref.read(mushafThemeProvider);
  final db = ref.read(quranDbProvider);
  final userDb = ref.read(userDbProvider);

  final ayah = await db.ayahById(ayahId);
  if (ayah == null || !context.mounted) return;
  final surahs = await db.allSurahs();
  final bookmarked = await userDb.isBookmarked(ayahId);
  if (!context.mounted) return;
  final surah = surahs.firstWhere((s) => s.id == ayah.surahId);
  final reference = 'سورة ${surah.nameAr} — الآية ${toArabicDigits(ayah.ayahNum)}';
  final shareText = '﴿${ayah.textUthmani}﴾\n$reference';

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: theme.paper,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.85,
    ),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
            child: Text(
              reference,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: theme.uiText,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: Text(
              ayah.textUthmani,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: kHafsFont,
                fontSize: 18,
                color: theme.quranText,
                height: 1.7,
              ),
            ),
          ),
          const Divider(),
          ListTile(
            leading: Icon(Icons.menu_book, color: theme.marker),
            title: const Text('التفسير'),
            onTap: () {
              Navigator.pop(sheetContext);
              showTafsirSheet(context, ref, ayahId);
            },
          ),
          ListTile(
            leading: Icon(
              bookmarked ? Icons.bookmark : Icons.bookmark_add_outlined,
              color: theme.marker,
            ),
            title: Text(
                bookmarked ? 'إزالة العلامة المرجعية' : 'إضافة علامة مرجعية'),
            onTap: () async {
              final added = await userDb.toggleBookmark(ayahId);
              if (sheetContext.mounted) Navigator.pop(sheetContext);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(added
                        ? '✓ أُضيفت العلامة المرجعية'
                        : 'أُزيلت العلامة المرجعية'),
                    duration: const Duration(milliseconds: 1500),
                  ),
                );
              }
            },
          ),
          ListTile(
            leading: Icon(Icons.edit_note, color: theme.marker),
            title: const Text('ملاحظة'),
            onTap: () async {
              Navigator.pop(sheetContext);
              final notes = await userDb.notesForAyah(ayahId);
              if (context.mounted) {
                await showNoteEditor(
                  context,
                  ref,
                  ayahId,
                  existing: notes.isEmpty ? null : notes.first,
                );
              }
            },
          ),
          ListTile(
            leading: Icon(Icons.copy, color: theme.marker),
            title: const Text('نسخ الآية'),
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: shareText));
              if (sheetContext.mounted) {
                Navigator.pop(sheetContext);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('نُسخت الآية')),
                );
              }
            },
          ),
          ListTile(
            leading: Icon(Icons.share, color: theme.marker),
            title: const Text('مشاركة'),
            onTap: () {
              Navigator.pop(sheetContext);
              SharePlus.instance.share(ShareParams(text: shareText));
            },
          ),
          ListTile(
            leading: Icon(Icons.headphones, color: theme.marker),
            title: const Text('تشغيل التلاوة'),
            onTap: () {
              Navigator.pop(sheetContext);
              showAudioSheet(context, ref, ayahId);
            },
          ),
        ],
        ),
      ),
    ),
  );
}
