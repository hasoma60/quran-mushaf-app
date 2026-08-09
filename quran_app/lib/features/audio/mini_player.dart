import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/arabic/arabic_digits.dart';
import '../../core/settings/settings_providers.dart';
import 'audio_controller.dart';

/// شريط تشغيل مصغر يظهر أسفل الشاشة أثناء التلاوة.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(audioControllerProvider);
    final theme = ref.watch(mushafThemeProvider);
    if (state == null) return const SizedBox.shrink();

    final controller = ref.read(audioControllerProvider.notifier);
    final ayah = state.currentAyah;

    return Material(
      color: theme.chromeBar,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Row(
            children: [
              IconButton(
                tooltip: 'إيقاف',
                icon: Icon(Icons.close, color: theme.chromeText, size: 20),
                onPressed: controller.stop,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'سورة ${state.surah.nameAr}'
                      '${ayah == null ? '' : ' — الآية ${toArabicDigits(ayah.ayahNum)}'}',
                      style: TextStyle(
                        color: theme.chromeText,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      state.reciter.nameAr,
                      style: TextStyle(
                        color: theme.chromeText.withValues(alpha: 0.7),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<double>(
                tooltip: 'السرعة',
                icon: Text(
                  '${state.speed}×',
                  style: TextStyle(color: theme.chromeText, fontSize: 13),
                ),
                onSelected: controller.setSpeed,
                itemBuilder: (_) => [
                  for (final s in [0.75, 1.0, 1.25, 1.5])
                    PopupMenuItem(value: s, child: Text('$s×')),
                ],
              ),
              IconButton(
                tooltip: 'تكرار',
                icon: Icon(
                  switch (state.repeat) {
                    AyahRepeatMode.none => Icons.repeat,
                    AyahRepeatMode.ayah => Icons.repeat_one_on,
                    AyahRepeatMode.surah => Icons.repeat_on,
                  },
                  color: theme.chromeText,
                  size: 20,
                ),
                onPressed: () => controller.setRepeat(switch (state.repeat) {
                  AyahRepeatMode.none => AyahRepeatMode.ayah,
                  AyahRepeatMode.ayah => AyahRepeatMode.surah,
                  AyahRepeatMode.surah => AyahRepeatMode.none,
                }),
              ),
              IconButton(
                tooltip: 'الآية السابقة',
                icon: Icon(Icons.skip_next, color: theme.chromeText),
                onPressed: controller.previousAyah,
              ),
              IconButton(
                tooltip: state.playing ? 'إيقاف مؤقت' : 'تشغيل',
                icon: Icon(
                  state.playing ? Icons.pause_circle : Icons.play_circle,
                  color: theme.chromeText,
                  size: 34,
                ),
                onPressed: controller.togglePlay,
              ),
              IconButton(
                tooltip: 'الآية التالية',
                icon: Icon(Icons.skip_previous, color: theme.chromeText),
                onPressed: controller.nextAyah,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
