import 'package:flutter/material.dart';

import '../../core/arabic/arabic_normalizer.dart';
import '../../core/db/models.dart';
import '../../core/theme/mushaf_theme.dart';
import '../reader/adaptive/page_segments.dart';

/// نافذة معنى الكلمة: تظهر فوق الكلمة المنقورة مباشرة.
///
/// المصدر: «كلمات القرآن تفسير وبيان» — يشرح الكلمات الغريبة فقط،
/// فإن لم تكن الكلمة مشروحة عُرضت معاني كلمات الآية كلها إن وُجدت.
class WordMeaningPopup {
  static OverlayEntry? _entry;

  static void dismiss() {
    _entry?.remove();
    _entry = null;
  }

  static void show({
    required BuildContext context,
    required PageWord word,
    required Rect wordRect,
    required List<WordGloss> ayahGlosses,
    required MushafTheme theme,
  }) {
    dismiss();

    final tappedPlain = normalizeArabic(word.textUthmani ?? word.textHafs);
    final matches = ayahGlosses
        .where((g) =>
            g.phrasePlain.contains(tappedPlain) && tappedPlain.isNotEmpty)
        .toList();
    final toShow = matches.isNotEmpty ? matches : ayahGlosses;

    final overlay = Overlay.of(context);
    final screen = MediaQuery.sizeOf(context);

    _entry = OverlayEntry(
      builder: (context) {
        const width = 320.0;
        final left =
            (wordRect.center.dx - width / 2).clamp(12.0, screen.width - width - 12.0);
        final showAbove = wordRect.top > screen.height * 0.35;

        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: dismiss,
              ),
            ),
            Positioned(
              left: left,
              width: width,
              top: showAbove ? null : wordRect.bottom + 10,
              bottom: showAbove ? screen.height - wordRect.top + 10 : null,
              child: _PopupCard(
                word: word,
                glosses: toShow,
                matched: matches.isNotEmpty,
                theme: theme,
              ),
            ),
          ],
        );
      },
    );
    overlay.insert(_entry!);
  }
}

class _PopupCard extends StatelessWidget {
  const _PopupCard({
    required this.word,
    required this.glosses,
    required this.matched,
    required this.theme,
  });

  final PageWord word;
  final List<WordGloss> glosses;
  final bool matched;
  final MushafTheme theme;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 8,
      borderRadius: BorderRadius.circular(14),
      color: theme.paper,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: theme.frame, width: 1.2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              word.textHafs,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: kHafsFont,
                fontSize: 30,
                color: theme.quranText,
              ),
            ),
            const SizedBox(height: 8),
            if (glosses.isEmpty)
              Text(
                'لا يوجد شرح لهذه الكلمة في «كلمات القرآن»',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: theme.uiText),
              )
            else ...[
              if (!matched)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    'معاني كلمات الآية:',
                    style: TextStyle(
                      fontSize: 13,
                      color: theme.uiText.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              for (final g in glosses.take(6))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(
                        text: g.phrase.isEmpty ? '' : '${g.phrase}: ',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: theme.marker,
                          fontSize: 16,
                        ),
                      ),
                      TextSpan(
                        text: g.meaning,
                        style: TextStyle(fontSize: 16, color: theme.uiText),
                      ),
                    ]),
                    textDirection: TextDirection.rtl,
                  ),
                ),
            ],
            const SizedBox(height: 4),
            Text(
              'كلمات القرآن — تفسير وبيان',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: theme.uiText.withValues(alpha: 0.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
