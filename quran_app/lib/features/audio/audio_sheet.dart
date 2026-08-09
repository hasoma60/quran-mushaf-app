import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/arabic/arabic_digits.dart';
import '../../core/db/db_providers.dart';
import '../../core/settings/settings_providers.dart';
import 'audio_controller.dart';
import 'audio_downloader.dart';
import 'reciters.dart';

/// ورقة التلاوة: اختيار القارئ، التشغيل من آية، وتنزيل السورة للاستماع
/// دون اتصال.
Future<void> showAudioSheet(BuildContext context, WidgetRef ref, int ayahId) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: ref.read(mushafThemeProvider).paper,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _AudioSheet(ayahId: ayahId),
  );
}

class _AudioSheet extends ConsumerStatefulWidget {
  const _AudioSheet({required this.ayahId});

  final int ayahId;

  @override
  ConsumerState<_AudioSheet> createState() => _AudioSheetState();
}

class _AudioSheetState extends ConsumerState<_AudioSheet> {
  static const _prefKey = 'reciterId';
  late String _reciterId = ref
          .read(sharedPrefsProvider)
          .getString(_prefKey) ??
      reciters.first.id;

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(mushafThemeProvider);
    final downloads = ref.watch(audioDownloaderProvider);

    return SafeArea(
      child: FutureBuilder(
        future: () async {
          final db = ref.read(quranDbProvider);
          final ayah = await db.ayahById(widget.ayahId);
          final surahs = await db.allSurahs();
          return (ayah: ayah, surahs: surahs);
        }(),
        builder: (context, snapshot) {
          final ayah = snapshot.data?.ayah;
          if (ayah == null) {
            return const SizedBox(
                height: 200, child: Center(child: CircularProgressIndicator()));
          }
          final surah = snapshot.data!.surahs
              .firstWhere((s) => s.id == ayah.surahId);
          final reciter = reciterById(_reciterId);
          final key = AudioDownloader.keyOf(reciter.id, surah.id);
          final progress = downloads[key];

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'تلاوة سورة ${surah.nameAr} — من الآية ${toArabicDigits(ayah.ayahNum)}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: theme.uiText,
                  ),
                ),
                const SizedBox(height: 14),
                Text('القارئ', style: TextStyle(color: theme.uiText)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: _reciterId,
                  items: [
                    for (final r in reciters)
                      DropdownMenuItem(value: r.id, child: Text(r.nameAr)),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setState(() => _reciterId = v);
                      ref.read(sharedPrefsProvider).setString(_prefKey, v);
                    }
                  },
                  decoration: InputDecoration(
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('تشغيل التلاوة'),
                  onPressed: () {
                    Navigator.pop(context);
                    ref
                        .read(audioControllerProvider.notifier)
                        .playFromAyah(widget.ayahId, reciter: reciter);
                  },
                ),
                const SizedBox(height: 8),
                if (progress != null) ...[
                  LinearProgressIndicator(value: progress.fraction),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'تنزيل ${toArabicDigits(progress.done)}/'
                        '${toArabicDigits(progress.total)}',
                        style: TextStyle(color: theme.uiText, fontSize: 13),
                      ),
                      TextButton(
                        onPressed: () => ref
                            .read(audioDownloaderProvider.notifier)
                            .cancelDownload(reciter.id, surah.id),
                        child: const Text('إلغاء'),
                      ),
                    ],
                  ),
                ] else
                  FutureBuilder<bool>(
                    future: ref
                        .read(audioDownloaderProvider.notifier)
                        .isDownloaded(reciter.id, surah.id),
                    builder: (context, downloaded) => downloaded.data == true
                        ? OutlinedButton.icon(
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('حذف التنزيل'),
                            onPressed: () async {
                              await ref
                                  .read(audioDownloaderProvider.notifier)
                                  .delete(reciter, surah.id, surah.ayahCount);
                              if (context.mounted) setState(() {});
                            },
                          )
                        : OutlinedButton.icon(
                            icon: const Icon(Icons.download),
                            label: Text(
                                'تنزيل السورة كاملة (${toArabicDigits(surah.ayahCount)} آية)'),
                            onPressed: () => ref
                                .read(audioDownloaderProvider.notifier)
                                .download(reciter, surah.id, surah.ayahCount),
                          ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
