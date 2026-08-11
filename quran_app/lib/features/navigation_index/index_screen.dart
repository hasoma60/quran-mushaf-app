import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/arabic/arabic_digits.dart';
import '../../core/db/db_providers.dart';
import '../../core/settings/settings_providers.dart';
import '../azkar/azkar_screen.dart';
import '../reader/reader_providers.dart';

/// يفتح السورة عند آخر موضع قراءة داخلها إن وُجد، وإلا عند أولها.
Future<void> openSurah(WidgetRef ref, int surahId, int startPage) async {
  final saved =
      await ref.read(userDbProvider).getState('surahLast:$surahId');
  final page = int.tryParse(saved ?? '') ?? startPage;
  ref.read(currentPageProvider.notifier).set(page);
}

/// فهرس المصحف: السور، الأجزاء، والانتقال المباشر لصفحة.
class IndexScreen extends ConsumerWidget {
  const IndexScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(mushafThemeProvider);

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: theme.paper,
        appBar: AppBar(
          backgroundColor: theme.chromeBar,
          foregroundColor: theme.chromeText,
          title: const Text('الفهرس'),
          bottom: TabBar(
            labelColor: theme.chromeText,
            unselectedLabelColor: theme.chromeText.withValues(alpha: 0.6),
            indicatorColor: theme.marker,
            tabs: const [
              Tab(text: 'السور'),
              Tab(text: 'الأجزاء'),
              Tab(text: 'صفحة'),
              Tab(text: 'الأذكار'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [_SurahTab(), _JuzTab(), _PageTab(), AzkarChaptersBody()],
        ),
      ),
    );
  }
}

class _SurahTab extends ConsumerWidget {
  const _SurahTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(mushafThemeProvider);
    final surahs = ref.watch(surahListProvider);

    return surahs.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('$e')),
      data: (list) => ListView.separated(
        itemCount: list.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, i) {
          final s = list[i];
          return ListTile(
            leading: CircleAvatar(
              backgroundColor: theme.frameFill,
              foregroundColor: theme.uiText,
              child: Text(toArabicDigits(s.id),
                  style: const TextStyle(fontSize: 14)),
            ),
            title: Text('سورة ${s.nameAr}',
                style: TextStyle(fontSize: 18, color: theme.uiText)),
            subtitle: Text(
              '${s.revelationPlace} · ${toArabicDigits(s.ayahCount)} آية',
              style: TextStyle(color: theme.uiText.withValues(alpha: 0.65)),
            ),
            trailing: Text(
              'ص ${toArabicDigits(s.startPage)}',
              style: TextStyle(color: theme.marker, fontSize: 14),
            ),
            onTap: () async {
              await openSurah(ref, s.id, s.startPage);
              if (context.mounted) Navigator.pop(context);
            },
          );
        },
      ),
    );
  }
}

class _JuzTab extends ConsumerWidget {
  const _JuzTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(mushafThemeProvider);
    final juzs = ref.watch(juzListProvider);

    return juzs.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('$e')),
      data: (list) => ListView.separated(
        itemCount: list.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, i) {
          final j = list[i];
          return ListTile(
            leading: CircleAvatar(
              backgroundColor: theme.frameFill,
              foregroundColor: theme.uiText,
              child: Text(toArabicDigits(j.id),
                  style: const TextStyle(fontSize: 14)),
            ),
            title: Text(j.nameAr,
                style: TextStyle(fontSize: 18, color: theme.uiText)),
            trailing: Text(
              'ص ${toArabicDigits(j.page)}',
              style: TextStyle(color: theme.marker, fontSize: 14),
            ),
            onTap: () {
              ref.read(currentPageProvider.notifier).set(j.page);
              Navigator.pop(context);
            },
          );
        },
      ),
    );
  }
}

class _PageTab extends ConsumerStatefulWidget {
  const _PageTab();

  @override
  ConsumerState<_PageTab> createState() => _PageTabState();
}

class _PageTabState extends ConsumerState<_PageTab> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go() {
    final west = _controller.text.replaceAllMapped(
        RegExp('[٠-٩]'), (m) => '${m.group(0)!.codeUnitAt(0) - 0x0660}');
    final page = int.tryParse(west.trim());
    if (page != null && page >= 1 && page <= 604) {
      ref.read(currentPageProvider.notifier).set(page);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(mushafThemeProvider);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          TextField(
            controller: _controller,
            keyboardType: TextInputType.number,
            style: TextStyle(fontSize: 22, color: theme.uiText),
            textAlign: TextAlign.center,
            decoration: InputDecoration(
              labelText: 'رقم الصفحة (١ - ٦٠٤)',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onSubmitted: (_) => _go(),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _go,
            icon: const Icon(Icons.auto_stories),
            label: const Text('انتقال'),
          ),
        ],
      ),
    );
  }
}
