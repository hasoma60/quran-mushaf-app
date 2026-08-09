import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/arabic/arabic_digits.dart';
import '../../core/db/db_providers.dart';
import '../../core/db/models.dart';
import '../reader/reader_providers.dart';
import 'reciters.dart';

/// وضع التكرار.
enum AyahRepeatMode { none, ayah, surah }

/// حالة التشغيل الحالية.
class AudioState {
  const AudioState({
    required this.reciter,
    required this.surah,
    required this.ayahs,
    required this.currentIndex,
    required this.playing,
    required this.repeat,
    required this.speed,
  });

  final Reciter reciter;
  final Surah surah;
  final List<AyahMeta> ayahs;
  final int currentIndex;
  final bool playing;
  final AyahRepeatMode repeat;
  final double speed;

  AyahMeta? get currentAyah =>
      (currentIndex >= 0 && currentIndex < ayahs.length)
          ? ayahs[currentIndex]
          : null;

  AudioState copyWith({
    int? currentIndex,
    bool? playing,
    AyahRepeatMode? repeat,
    double? speed,
  }) =>
      AudioState(
        reciter: reciter,
        surah: surah,
        ayahs: ayahs,
        currentIndex: currentIndex ?? this.currentIndex,
        playing: playing ?? this.playing,
        repeat: repeat ?? this.repeat,
        speed: speed ?? this.speed,
      );
}

class AudioController extends Notifier<AudioState?> {
  AudioPlayer? _player;
  StreamSubscription<int?>? _indexSub;
  StreamSubscription<bool>? _playingSub;
  Timer? _sleepTimer;

  AudioPlayer get player => _player ??= AudioPlayer();

  @override
  AudioState? build() {
    ref.onDispose(() {
      _indexSub?.cancel();
      _playingSub?.cancel();
      _sleepTimer?.cancel();
      _player?.dispose();
    });
    return null;
  }

  static Future<Directory> audioDir(String reciterId) async {
    final docs = await getApplicationSupportDirectory();
    return Directory(p.join(docs.path, 'audio', reciterId));
  }

  /// يبدأ تشغيل سورة من آية محددة.
  Future<void> playFromAyah(int ayahId, {Reciter? reciter}) async {
    final db = ref.read(quranDbProvider);
    final ayah = await db.ayahById(ayahId);
    if (ayah == null) return;
    final surahs = await db.allSurahs();
    final surah = surahs.firstWhere((s) => s.id == ayah.surahId);

    final chosen = reciter ?? state?.reciter ?? reciters.first;
    final dir = await audioDir(chosen.id);

    // كل آيات السورة بالترتيب.
    final ayahs = await db.ayahsOfSurah(surah.id);
    if (ayahs.isEmpty) return;

    final sources = <AudioSource>[];
    for (final a in ayahs) {
      final file = File(p.join(dir.path, chosen.ayahFileName(surah.id, a.ayahNum)));
      final uri = file.existsSync()
          ? Uri.file(file.path)
          : Uri.parse(chosen.ayahUrl(surah.id, a.ayahNum));
      sources.add(AudioSource.uri(
        uri,
        tag: MediaItem(
          id: '${surah.id}:${a.ayahNum}',
          title: 'سورة ${surah.nameAr} — الآية ${toArabicDigits(a.ayahNum)}',
          artist: chosen.nameAr,
          album: 'المصحف',
        ),
      ));
    }

    final initialIndex = ayahs.indexWhere((a) => a.id == ayahId);

    state = AudioState(
      reciter: chosen,
      surah: surah,
      ayahs: ayahs,
      currentIndex: initialIndex < 0 ? 0 : initialIndex,
      playing: true,
      repeat: state?.repeat ?? AyahRepeatMode.none,
      speed: state?.speed ?? 1.0,
    );

    _indexSub?.cancel();
    _playingSub?.cancel();

    await player.setAudioSources(
      sources,
      initialIndex: initialIndex < 0 ? 0 : initialIndex,
    );
    await player.setSpeed(state!.speed);
    _applyRepeat(state!.repeat);

    _indexSub = player.currentIndexStream.listen((index) {
      final s = state;
      if (index == null || s == null) return;
      state = s.copyWith(currentIndex: index);
      final ayah = state!.currentAyah;
      if (ayah != null) {
        ref.read(highlightedAyahProvider.notifier).hold(ayah.id, ayah.page);
        // قلب الصفحة تلقائيًا مع التلاوة.
        if (ref.read(currentPageProvider) != ayah.page) {
          ref.read(currentPageProvider.notifier).set(ayah.page);
        }
      }
    });
    _playingSub = player.playingStream.listen((playing) {
      final s = state;
      if (s != null && s.playing != playing) {
        state = s.copyWith(playing: playing);
      }
    });

    unawaited(player.play());
  }

  void _applyRepeat(AyahRepeatMode mode) {
    switch (mode) {
      case AyahRepeatMode.none:
        player.setLoopMode(LoopMode.off);
      case AyahRepeatMode.ayah:
        player.setLoopMode(LoopMode.one);
      case AyahRepeatMode.surah:
        player.setLoopMode(LoopMode.all);
    }
  }

  void setRepeat(AyahRepeatMode mode) {
    final s = state;
    if (s == null) return;
    state = s.copyWith(repeat: mode);
    _applyRepeat(mode);
  }

  Future<void> setSpeed(double speed) async {
    final s = state;
    if (s == null) return;
    state = s.copyWith(speed: speed);
    await player.setSpeed(speed);
  }

  void setSleepTimer(Duration? duration) {
    _sleepTimer?.cancel();
    if (duration != null) {
      _sleepTimer = Timer(duration, () => player.pause());
    }
  }

  Future<void> togglePlay() async {
    if (player.playing) {
      await player.pause();
    } else {
      await player.play();
    }
  }

  Future<void> nextAyah() => player.seekToNext();

  Future<void> previousAyah() => player.seekToPrevious();

  Future<void> stop() async {
    await player.stop();
    _indexSub?.cancel();
    _playingSub?.cancel();
    _sleepTimer?.cancel();
    ref.read(highlightedAyahProvider.notifier).clear();
    state = null;
  }
}

final audioControllerProvider =
    NotifierProvider<AudioController, AudioState?>(AudioController.new);
