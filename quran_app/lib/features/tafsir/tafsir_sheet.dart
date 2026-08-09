import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/arabic/arabic_digits.dart';
import '../../core/db/db_providers.dart';
import '../../core/settings/settings_providers.dart';
import '../reader/adaptive/page_segments.dart';

/// ورقة التفسير: كتب متعددة مع تنقل بين الآيات وتحكم بحجم النص.
Future<void> showTafsirSheet(BuildContext context, WidgetRef ref, int ayahId) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => TafsirSheet(initialAyahId: ayahId),
  );
}

class TafsirSheet extends ConsumerStatefulWidget {
  const TafsirSheet({super.key, required this.initialAyahId});

  final int initialAyahId;

  @override
  ConsumerState<TafsirSheet> createState() => _TafsirSheetState();
}

class _TafsirSheetState extends ConsumerState<TafsirSheet> {
  late int _ayahId = widget.initialAyahId;
  int? _bookId;
  double _textScale = 1.0;

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(mushafThemeProvider);
    final db = ref.watch(quranDbProvider);

    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) => Container(
        decoration: BoxDecoration(
          color: theme.paper,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: Border.all(color: theme.frame),
        ),
        child: FutureBuilder(
          future: () async {
            final books = await db.tafsirBooks();
            final bookId = _bookId ?? (books.isEmpty ? null : books.first.id);
            final ayah = await db.ayahById(_ayahId);
            final surahs = await db.allSurahs();
            final entry =
                bookId == null ? null : await db.tafsirForAyah(bookId, _ayahId);
            return (books: books, bookId: bookId, ayah: ayah, surahs: surahs, entry: entry);
          }(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final d = snapshot.data!;
            final ayah = d.ayah;
            if (ayah == null) return const SizedBox.shrink();
            final surah =
                d.surahs.firstWhere((s) => s.id == ayah.surahId);

            return Column(
              children: [
                const SizedBox(height: 8),
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.frame,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'الآية السابقة',
                        onPressed: _ayahId <= 1
                            ? null
                            : () => setState(() => _ayahId--),
                        icon: const Icon(Icons.chevron_right),
                      ),
                      Expanded(
                        child: Text(
                          'سورة ${surah.nameAr} — الآية ${toArabicDigits(ayah.ayahNum)}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: theme.uiText,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'الآية التالية',
                        onPressed: _ayahId >= 6236
                            ? null
                            : () => setState(() => _ayahId++),
                        icon: const Icon(Icons.chevron_left),
                      ),
                    ],
                  ),
                ),
                Text(
                  ayah.textUthmani,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: kHafsFont,
                    fontSize: 20,
                    color: theme.quranText,
                    height: 1.8,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final book in d.books)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ChoiceChip(
                          label: Text(book.nameAr),
                          selected: book.id == d.bookId,
                          onSelected: (_) =>
                              setState(() => _bookId = book.id),
                        ),
                      ),
                    IconButton(
                      tooltip: 'تكبير النص',
                      onPressed: () => setState(() =>
                          _textScale = (_textScale + 0.1).clamp(0.8, 1.8)),
                      icon: const Icon(Icons.text_increase),
                    ),
                    IconButton(
                      tooltip: 'تصغير النص',
                      onPressed: () => setState(() =>
                          _textScale = (_textScale - 0.1).clamp(0.8, 1.8)),
                      icon: const Icon(Icons.text_decrease),
                    ),
                  ],
                ),
                const Divider(height: 16),
                Expanded(
                  child: d.entry == null
                      ? Center(
                          child: Text(
                            'لا يتوفر تفسير لهذه الآية',
                            style: TextStyle(color: theme.uiText),
                          ),
                        )
                      : SingleChildScrollView(
                          controller: scrollController,
                          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                          child: Text(
                            _stripHtml(d.entry!.text),
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              fontSize: 17 * _textScale,
                              height: 1.9,
                              color: theme.uiText,
                            ),
                          ),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

String _stripHtml(String html) => html
    .replaceAll(RegExp(r'<br\s*/?>'), '\n')
    .replaceAll(RegExp(r'</p>'), '\n\n')
    .replaceAll(RegExp(r'<[^>]+>'), '')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .trim();
