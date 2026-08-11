import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/arabic/arabic_digits.dart';
import '../../core/db/db_providers.dart';
import '../../core/settings/settings_providers.dart';
import 'azkar_providers.dart';
import 'azkar_reader_screen.dart';

/// الأبواب المفضلة من حصن المسلم.
class AzkarFavoritesScreen extends ConsumerWidget {
  const AzkarFavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(mushafThemeProvider);
    final chapters = ref.watch(azkarChaptersProvider);
    final favorites =
        ref.watch(azkarFavoriteIdsProvider).value ?? const <int>{};

    return Scaffold(
      backgroundColor: theme.paper,
      appBar: AppBar(
        backgroundColor: theme.chromeBar,
        foregroundColor: theme.chromeText,
        title: const Text('الأذكار المفضلة'),
      ),
      body: chapters.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) {
          final favChapters = [
            for (final c in list)
              if (favorites.contains(c.id)) c,
          ];
          if (favChapters.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'لا توجد أذكار مفضلة بعد —\nاضغط ★ بجوار أي باب لإضافته',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 16,
                      height: 1.8,
                      color: theme.uiText.withValues(alpha: 0.6)),
                ),
              ),
            );
          }
          return ListView.separated(
            itemCount: favChapters.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final c = favChapters[i];
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: theme.frameFill,
                  foregroundColor: theme.uiText,
                  child: Text(toArabicDigits(c.sort + 1),
                      style: const TextStyle(fontSize: 13)),
                ),
                title: Text(c.name,
                    style: TextStyle(fontSize: 18, color: theme.uiText)),
                trailing: IconButton(
                  icon: Icon(Icons.star, color: theme.marker),
                  tooltip: 'إزالة من المفضلة',
                  onPressed: () =>
                      ref.read(userDbProvider).toggleAzkarFavorite(c.id),
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AzkarReaderScreen(chapterId: c.id),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
