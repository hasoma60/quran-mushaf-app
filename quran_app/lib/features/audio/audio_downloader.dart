import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../core/db/db_providers.dart';
import '../../core/db/user_db.dart';
import 'audio_controller.dart';
import 'reciters.dart';

/// حالة تنزيل سورة واحدة.
class DownloadProgress {
  const DownloadProgress({required this.done, required this.total});

  final int done;
  final int total;

  double get fraction => total == 0 ? 0 : done / total;
}

/// منزّل تلاوات: يجلب ملفات آيات السورة للقارئ ويثبتها للاستماع دون اتصال.
class AudioDownloader extends Notifier<Map<String, DownloadProgress>> {
  final _dio = Dio();
  final _cancels = <String, CancelToken>{};

  static String keyOf(String reciterId, int surah) => '$reciterId:$surah';

  @override
  Map<String, DownloadProgress> build() => {};

  UserDb get _userDb => ref.read(userDbProvider);

  /// هل سورة منزلة كاملة؟
  Future<bool> isDownloaded(String reciterId, int surah) async {
    final rows = await (_userDb.select(_userDb.downloadedAudio)
          ..where((d) =>
              d.reciterId.equals(reciterId) & d.surah.equals(surah)))
        .get();
    return rows.isNotEmpty;
  }

  Future<void> download(Reciter reciter, int surah, int ayahCount) async {
    final key = keyOf(reciter.id, surah);
    if (state.containsKey(key)) return; // جارٍ بالفعل

    final cancel = CancelToken();
    _cancels[key] = cancel;
    state = {...state, key: DownloadProgress(done: 0, total: ayahCount)};

    final dir = await AudioController.audioDir(reciter.id);
    await dir.create(recursive: true);
    var bytes = 0;

    try {
      for (var n = 1; n <= ayahCount; n++) {
        if (cancel.isCancelled) break;
        final file = File(p.join(dir.path, reciter.ayahFileName(surah, n)));
        if (!file.existsSync() || file.lengthSync() == 0) {
          await _dio.download(
            reciter.ayahUrl(surah, n),
            file.path,
            cancelToken: cancel,
          );
        }
        bytes += file.lengthSync();
        state = {
          ...state,
          key: DownloadProgress(done: n, total: ayahCount),
        };
      }
      if (!cancel.isCancelled) {
        await _userDb.into(_userDb.downloadedAudio).insertOnConflictUpdate(
              DownloadedAudioCompanion.insert(
                reciterId: reciter.id,
                surah: surah,
                path: dir.path,
                bytes: Value(bytes),
              ),
            );
      }
    } on DioException {
      // انقطاع الشبكة أو إلغاء — تبقى الملفات المكتملة للاستئناف لاحقًا.
    } finally {
      _cancels.remove(key);
      state = {...state}..remove(key);
    }
  }

  void cancelDownload(String reciterId, int surah) {
    _cancels[keyOf(reciterId, surah)]?.cancel();
  }

  Future<void> delete(Reciter reciter, int surah, int ayahCount) async {
    final dir = await AudioController.audioDir(reciter.id);
    for (var n = 1; n <= ayahCount; n++) {
      final file = File(p.join(dir.path, reciter.ayahFileName(surah, n)));
      if (file.existsSync()) await file.delete();
    }
    await (_userDb.delete(_userDb.downloadedAudio)
          ..where((d) =>
              d.reciterId.equals(reciter.id) & d.surah.equals(surah)))
        .go();
  }
}

final audioDownloaderProvider =
    NotifierProvider<AudioDownloader, Map<String, DownloadProgress>>(
        AudioDownloader.new);
