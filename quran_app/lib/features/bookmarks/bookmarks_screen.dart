import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/arabic/arabic_digits.dart';
import '../../core/db/db_providers.dart';
import '../../core/db/models.dart';
import '../../core/settings/settings_providers.dart';
import '../notes/note_editor.dart';
import '../reader/adaptive/page_segments.dart';
import '../reader/reader_providers.dart';

/// شاشة العلامات والملاحظات.
class BookmarksScreen extends ConsumerWidget {
  const BookmarksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(mushafThemeProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: theme.paper,
        appBar: AppBar(
          backgroundColor: theme.chromeBar,
          foregroundColor: theme.chromeText,
          title: const Text('العلامات والملاحظات'),
          bottom: TabBar(
            labelColor: theme.chromeText,
            unselectedLabelColor: theme.chromeText.withValues(alpha: 0.6),
            indicatorColor: theme.marker,
            tabs: const [
              Tab(text: 'العلامات'),
              Tab(text: 'الملاحظات'),
            ],
          ),
        ),
        body: const TabBarView(children: [_BookmarksTab(), _NotesTab()]),
      ),
    );
  }
}

Future<void> _jumpTo(BuildContext context, WidgetRef ref, int ayahId) async {
  final meta = await ref.read(quranDbProvider).ayahById(ayahId);
  if (meta == null || !context.mounted) return;
  ref.read(currentPageProvider.notifier).set(meta.page);
  ref.read(highlightedAyahProvider.notifier).flash(ayahId, meta.page);
  Navigator.of(context).popUntil((r) => r.isFirst);
}

class _AyahPreview extends ConsumerWidget {
  const _AyahPreview({required this.ayahId, this.trailing});

  final int ayahId;
  final Widget? trailing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(mushafThemeProvider);
    final surahs = ref.watch(surahListProvider).value;

    return FutureBuilder<AyahMeta?>(
      future: ref.read(quranDbProvider).ayahById(ayahId),
      builder: (context, snapshot) {
        final meta = snapshot.data;
        if (meta == null) return const SizedBox(height: 56);
        final surahName = surahs == null
            ? '${meta.surahId}'
            : surahs.firstWhere((s) => s.id == meta.surahId).nameAr;
        return ListTile(
          title: Text(
            meta.textUthmani,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: kHafsFont,
              fontSize: 18,
              height: 1.8,
              color: theme.quranText,
            ),
          ),
          subtitle: Text(
            'سورة $surahName · الآية ${toArabicDigits(meta.ayahNum)} · '
            'الصفحة ${toArabicDigits(meta.page)}',
            style: TextStyle(color: theme.uiText.withValues(alpha: 0.65)),
          ),
          trailing: trailing,
          onTap: () => _jumpTo(context, ref, ayahId),
        );
      },
    );
  }
}

class _BookmarksTab extends ConsumerWidget {
  const _BookmarksTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(mushafThemeProvider);
    final userDb = ref.watch(userDbProvider);

    return StreamBuilder(
      stream: userDb.watchBookmarks(),
      builder: (context, snapshot) {
        final bookmarks = snapshot.data ?? const [];
        if (bookmarks.isEmpty) {
          return Center(
            child: Text(
              'لا توجد علامات بعد\nانقر مطولًا على آية ثم اختر «علامة مرجعية»',
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.uiText.withValues(alpha: 0.6)),
            ),
          );
        }
        return ListView.separated(
          itemCount: bookmarks.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, i) => _AyahPreview(
            ayahId: bookmarks[i].ayahId,
            trailing: IconButton(
              icon: Icon(Icons.bookmark_remove, color: theme.marker),
              tooltip: 'إزالة العلامة',
              onPressed: () => userDb.toggleBookmark(bookmarks[i].ayahId),
            ),
          ),
        );
      },
    );
  }
}

class _NotesTab extends ConsumerWidget {
  const _NotesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(mushafThemeProvider);
    final userDb = ref.watch(userDbProvider);

    return StreamBuilder(
      stream: userDb.watchNotes(),
      builder: (context, snapshot) {
        final notes = snapshot.data ?? const [];
        if (notes.isEmpty) {
          return Center(
            child: Text(
              'لا توجد ملاحظات بعد\nانقر مطولًا على آية ثم اختر «ملاحظة»',
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.uiText.withValues(alpha: 0.6)),
            ),
          );
        }
        return ListView.separated(
          itemCount: notes.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, i) {
            final note = notes[i];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _AyahPreview(
                  ayahId: note.ayahId,
                  trailing: IconButton(
                    icon: Icon(Icons.edit, color: theme.marker),
                    tooltip: 'تعديل الملاحظة',
                    onPressed: () =>
                        showNoteEditor(context, ref, note.ayahId,
                            existing: note),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Text(
                    note.body,
                    style: TextStyle(fontSize: 15, color: theme.uiText),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
