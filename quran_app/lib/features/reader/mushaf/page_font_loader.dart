import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// محمّل خطوط صفحات المصحف (QCF V2 — خط لكل صفحة).
///
/// يبحث عن الخط في أصول التطبيق أولًا ثم في مجلد حزمة الخطوط المنزلة
/// `appSupport/qpc_v2/`. الخطوط المسجلة لا تُلغى — نحتفظ بمجموعة
/// المسجل منها (بضع مئات كيلوبايت للخط).
class PageFontLoader {
  PageFontLoader._();

  static final PageFontLoader instance = PageFontLoader._();

  final Set<int> _registered = {};
  final Map<int, Future<bool>> _inFlight = {};
  Directory? _packDir;

  static String familyFor(int page) => 'QCF_P$page';

  Future<Directory> _getPackDir() async {
    return _packDir ??= Directory(
      p.join((await getApplicationSupportDirectory()).path, 'qpc_v2'),
    );
  }

  /// يضمن تسجيل خط الصفحة. يعيد false إن لم يتوفر ملف الخط.
  Future<bool> ensureLoaded(int page) {
    if (_registered.contains(page)) return Future.value(true);
    return _inFlight.putIfAbsent(page, () => _load(page));
  }

  Future<bool> _load(int page) async {
    try {
      final name = 'QCF2${page.toString().padLeft(3, '0')}.ttf';
      ByteData? data;
      try {
        data = await rootBundle.load('assets/fonts/qpc_v2/$name');
      } catch (_) {
        final file = File(p.join((await _getPackDir()).path, name));
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          data = ByteData.view(bytes.buffer);
        }
      }
      if (data == null) return false;
      final loader = FontLoader(familyFor(page))..addFont(Future.value(data));
      await loader.load();
      _registered.add(page);
      return true;
    } catch (_) {
      return false;
    } finally {
      _inFlight.remove(page);
    }
  }

  /// تسخين خطوط الصفحات المجاورة.
  void prefetch(int page) {
    for (final p in [page - 1, page + 1, page + 2]) {
      if (p >= 1 && p <= 604) ensureLoaded(p);
    }
  }
}
