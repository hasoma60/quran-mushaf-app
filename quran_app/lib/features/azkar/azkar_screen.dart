import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/arabic/arabic_digits.dart';
import '../../core/arabic/arabic_normalizer.dart';
import '../../core/db/db_providers.dart';
import '../../core/settings/settings_providers.dart';
import 'azkar_favorites_screen.dart';
import 'azkar_providers.dart';
import 'azkar_reader_screen.dart';
import 'reminders_sheet.dart';
import 'tasbih_screen.dart';

/// شاشة الأذكار المستقلة (تُستخدم عند الفتح من إشعار أو رابط داخلي).
class AzkarScreen extends ConsumerWidget {
  const AzkarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(mushafThemeProvider);
    return Scaffold(
      backgroundColor: theme.paper,
      appBar: AppBar(
        backgroundColor: theme.chromeBar,
        foregroundColor: theme.chromeText,
        title: const Text('الأذكار'),
      ),
      body: const AzkarChaptersBody(),
    );
  }
}

/// جسم قائمة أبواب حصن المسلم — يُستخدم داخل تبويب الفهرس وفي [AzkarScreen].
class AzkarChaptersBody extends ConsumerStatefulWidget {
  const AzkarChaptersBody({super.key});

  @override
  ConsumerState<AzkarChaptersBody> createState() => _AzkarChaptersBodyState();
}

class _AzkarChaptersBodyState extends ConsumerState<AzkarChaptersBody> {
  final _filterController = TextEditingController();
  String _filter = '';

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(mushafThemeProvider);
    final chapters = ref.watch(azkarChaptersProvider);
    final favorites =
        ref.watch(azkarFavoriteIdsProvider).value ?? const <int>{};

    return chapters.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('$e')),
      data: (list) {
        final needle = normalizeArabic(_filter);
        final filtered = needle.isEmpty
            ? list
            : [
                for (final c in list)
                  if (normalizeArabic(c.name).contains(needle)) c,
              ];
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  _QuickAction(
                    icon: Icons.touch_app_outlined,
                    label: 'السبحة',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const TasbihScreen()),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _QuickAction(
                    icon: Icons.star_outline,
                    label: 'المفضلة',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const AzkarFavoritesScreen()),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _QuickAction(
                    icon: Icons.notifications_active_outlined,
                    label: 'التذكير',
                    onTap: () => showRemindersSheet(context, ref),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                controller: _filterController,
                style: TextStyle(fontSize: 16, color: theme.uiText),
                decoration: InputDecoration(
                  hintText: 'ابحث في أبواب الأذكار...',
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  suffixIcon: _filter.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _filterController.clear();
                            setState(() => _filter = '');
                          },
                        ),
                ),
                onChanged: (v) => setState(() => _filter = v),
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        'لا نتائج',
                        style: TextStyle(
                            color: theme.uiText.withValues(alpha: 0.6)),
                      ),
                    )
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, i) {
                        final c = filtered[i];
                        final isFav = favorites.contains(c.id);
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: theme.frameFill,
                            foregroundColor: theme.uiText,
                            child: Text(toArabicDigits(c.sort + 1),
                                style: const TextStyle(fontSize: 13)),
                          ),
                          title: Text(c.name,
                              style: TextStyle(
                                  fontSize: 18, color: theme.uiText)),
                          trailing: IconButton(
                            icon: Icon(
                              isFav ? Icons.star : Icons.star_border,
                              color: isFav
                                  ? theme.marker
                                  : theme.uiText.withValues(alpha: 0.5),
                            ),
                            tooltip: isFav
                                ? 'إزالة من المفضلة'
                                : 'إضافة إلى المفضلة',
                            onPressed: () => ref
                                .read(userDbProvider)
                                .toggleAzkarFavorite(c.id),
                          ),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  AzkarReaderScreen(chapterId: c.id),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _QuickAction extends ConsumerWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(mushafThemeProvider);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: theme.frameFill,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.frame),
          ),
          child: Column(
            children: [
              Icon(icon, color: theme.marker, size: 26),
              const SizedBox(height: 4),
              Text(label,
                  style: TextStyle(fontSize: 14, color: theme.uiText)),
            ],
          ),
        ),
      ),
    );
  }
}
