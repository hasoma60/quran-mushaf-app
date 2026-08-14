import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/arabic/arabic_digits.dart';
import '../../core/db/db_providers.dart';
import '../../core/settings/settings_providers.dart';
import '../azkar/azkar_reader_screen.dart';
import '../reader/adaptive/page_segments.dart';
import '../reader/reader_providers.dart';
import '../tafsir/tafsir_sheet.dart';
import 'search_providers.dart';

/// شاشة البحث المتقدم: آيات، سور، تفسير، ملاحظات، وانتقال مباشر.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), () {
      ref.read(searchQueryProvider.notifier).set(value);
    });
  }

  Future<void> _jumpToAyah(int ayahId) async {
    final meta = await ref.read(quranDbProvider).ayahById(ayahId);
    if (meta == null || !mounted) return;
    ref.read(currentPageProvider.notifier).set(meta.page);
    ref.read(highlightedAyahProvider.notifier).flash(ayahId, meta.page);
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(mushafThemeProvider);
    final results = ref.watch(searchResultsProvider);

    return Scaffold(
      backgroundColor: theme.paper,
      appBar: AppBar(
        backgroundColor: theme.chromeBar,
        foregroundColor: theme.chromeText,
        title: TextField(
          controller: _controller,
          autofocus: true,
          onChanged: _onChanged,
          textDirection: TextDirection.rtl,
          style: TextStyle(color: theme.chromeText, fontSize: 18),
          decoration: InputDecoration(
            hintText: 'ابحث في القرآن والتفسير والأذكار...',
            hintStyle: TextStyle(
              color: theme.chromeText.withValues(alpha: 0.6),
              fontSize: 15,
            ),
            border: InputBorder.none,
          ),
        ),
      ),
      body: results.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('خطأ في البحث: $e')),
        data: (r) {
          if (_controller.text.trim().length < 2) {
            return Center(
              child: Text(
                'اكتب كلمتين أو أكثر من حرفين للبحث\nالبحث لا يتأثر بالتشكيل',
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.uiText.withValues(alpha: 0.6)),
              ),
            );
          }
          if (r.isEmpty) {
            return Center(
              child: Text(
                'لا توجد نتائج',
                style: TextStyle(color: theme.uiText),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              if (r.pageJump != null)
                Card(
                  color: theme.frameFill,
                  child: ListTile(
                    leading: Icon(Icons.auto_stories, color: theme.marker),
                    title: Text(
                        'الانتقال إلى الصفحة ${toArabicDigits(r.pageJump!)}'),
                    onTap: () {
                      ref.read(currentPageProvider.notifier).set(r.pageJump!);
                      Navigator.of(context).popUntil((route) => route.isFirst);
                    },
                  ),
                ),
              if (r.surahs.isNotEmpty) ...[
                _SectionTitle('السور', theme.uiText),
                for (final s in r.surahs)
                  ListTile(
                    leading: Icon(Icons.menu_book_outlined, color: theme.marker),
                    title: Text('سورة ${s.nameAr}'),
                    subtitle: Text(
                      '${s.revelationPlace} · ${toArabicDigits(s.ayahCount)} آية · '
                      'الصفحة ${toArabicDigits(s.startPage)}',
                    ),
                    onTap: () {
                      ref
                          .read(currentPageProvider.notifier)
                          .set(s.startPage);
                      Navigator.of(context).popUntil((route) => route.isFirst);
                    },
                  ),
              ],
              if (r.ayahs.isNotEmpty) ...[
                _SectionTitle('الآيات (${toArabicDigits(r.ayahs.length)})',
                    theme.uiText),
                for (final hit in r.ayahs)
                  _AyahResultTile(
                    snippet: hit.snippet,
                    surahId: hit.ayah.surahId,
                    ayahNum: hit.ayah.ayahNum,
                    page: hit.ayah.page,
                    textUthmani: hit.ayah.textUthmani,
                    onTap: () => _jumpToAyah(hit.ayah.id),
                  ),
              ],
              if (r.tafsir.isNotEmpty) ...[
                _SectionTitle('في التفسير', theme.uiText),
                for (final hit in r.tafsir)
                  ListTile(
                    leading: Icon(Icons.library_books_outlined,
                        color: theme.marker),
                    title: Text(
                      hit.snippet,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.rtl,
                    ),
                    subtitle: Text(hit.bookName),
                    onTap: () async {
                      await showTafsirSheet(
                          context, ref, hit.entry.fromAyahId);
                    },
                  ),
              ],
              if (r.azkar.isNotEmpty) ...[
                _SectionTitle('الأذكار', theme.uiText),
                for (final hit in r.azkar)
                  ListTile(
                    leading:
                        Icon(Icons.auto_awesome_outlined, color: theme.marker),
                    title: Text(
                      hit.snippet.isEmpty ? hit.chapterName : hit.snippet,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.rtl,
                    ),
                    subtitle:
                        hit.snippet.isEmpty ? null : Text(hit.chapterName),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            AzkarReaderScreen(chapterId: hit.chapterId),
                      ),
                    ),
                  ),
              ],
              if (r.notes.isNotEmpty) ...[
                _SectionTitle('في ملاحظاتك', theme.uiText),
                for (final n in r.notes)
                  ListTile(
                    leading: Icon(Icons.edit_note, color: theme.marker),
                    title: Text(
                      n.body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => _jumpToAyah(n.ayahId),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, this.color);

  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 14, 8, 6),
        child: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15,
            color: color.withValues(alpha: 0.75),
          ),
        ),
      );
}

class _AyahResultTile extends ConsumerWidget {
  const _AyahResultTile({
    required this.snippet,
    required this.surahId,
    required this.ayahNum,
    required this.page,
    required this.textUthmani,
    required this.onTap,
  });

  final String snippet;
  final int surahId;
  final int ayahNum;
  final int page;
  final String textUthmani;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(mushafThemeProvider);
    final surahs = ref.watch(surahListProvider).value;
    final surahName = surahs == null
        ? '$surahId'
        : surahs.firstWhere((s) => s.id == surahId).nameAr;

    return ListTile(
      title: Text(
        textUthmani,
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
        'سورة $surahName · الآية ${toArabicDigits(ayahNum)} · '
        'الصفحة ${toArabicDigits(page)}',
      ),
      onTap: onTap,
    );
  }
}
