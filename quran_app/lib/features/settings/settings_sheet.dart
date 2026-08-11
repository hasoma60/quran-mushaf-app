import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/arabic/arabic_digits.dart';
import '../../core/settings/settings_providers.dart';
import '../../core/theme/mushaf_theme.dart';
import '../azkar/reminders_sheet.dart';
import '../reader/reader_providers.dart';

/// ورقة الإعدادات: السمة، حجم الخط، إبقاء الشاشة مضاءة.
Future<void> showSettingsSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: ref.read(mushafThemeProvider).paper,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.85,
    ),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const SettingsSheet(),
  );
}

class SettingsSheet extends ConsumerWidget {
  const SettingsSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(mushafThemeProvider);
    final fontSize = ref.watch(fontSizeProvider);
    final keepAwake = ref.watch(keepAwakeProvider);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: theme.frame,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              'إعدادات العرض',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: theme.uiText,
              ),
            ),
            const SizedBox(height: 16),
            Text('السمة', style: TextStyle(color: theme.uiText)),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final preset in MushafTheme.presets)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () =>
                            ref.read(mushafThemeProvider.notifier).set(preset),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: preset.paper,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: preset.id == theme.id
                                  ? theme.marker
                                  : preset.frame,
                              width: preset.id == theme.id ? 2.5 : 1,
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                'قرآن',
                                style: TextStyle(
                                  color: preset.quranText,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                preset.nameAr,
                                style: TextStyle(
                                  color: preset.uiText,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text('وضع العرض', style: TextStyle(color: theme.uiText)),
            const SizedBox(height: 8),
            SegmentedButton<ReaderMode>(
              segments: const [
                ButtonSegment(
                  value: ReaderMode.adaptive,
                  label: Text('قراءة متكيفة'),
                  icon: Icon(Icons.text_fields),
                ),
                ButtonSegment(
                  value: ReaderMode.mushaf,
                  label: Text('مصحف مطابق'),
                  icon: Icon(Icons.auto_stories),
                ),
              ],
              selected: {ref.watch(readerModeProvider)},
              onSelectionChanged: (s) =>
                  ref.read(readerModeProvider.notifier).set(s.first),
            ),
            const SizedBox(height: 16),
            Text('نمط خط الآيات (القراءة المتكيفة)',
                style: TextStyle(color: theme.uiText)),
            const SizedBox(height: 8),
            SegmentedButton<QuranFontStyle>(
              segments: const [
                ButtonSegment(
                  value: QuranFontStyle.print,
                  label: Text('خط المصحف المطبوع'),
                ),
                ButtonSegment(
                  value: QuranFontStyle.hafs,
                  label: Text('حفص الرقمي'),
                ),
              ],
              selected: {ref.watch(quranFontStyleProvider)},
              onSelectionChanged: (s) =>
                  ref.read(quranFontStyleProvider.notifier).set(s.first),
            ),
            const SizedBox(height: 16),
            Text('حجم الخط', style: TextStyle(color: theme.uiText)),
            Row(
              children: [
                Icon(Icons.text_decrease, color: theme.uiText, size: 20),
                Expanded(
                  child: Slider(
                    value: fontSize,
                    min: FontSizeNotifier.min,
                    max: FontSizeNotifier.max,
                    divisions: 12,
                    activeColor: theme.marker,
                    onChanged: (v) =>
                        ref.read(fontSizeProvider.notifier).set(v),
                  ),
                ),
                Icon(Icons.text_increase, color: theme.uiText, size: 26),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('إبقاء الشاشة مضاءة',
                  style: TextStyle(color: theme.uiText)),
              value: keepAwake,
              activeThumbColor: theme.marker,
              onChanged: (v) => ref.read(keepAwakeProvider.notifier).set(v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('تمييز الكلمات المشروحة بلون',
                  style: TextStyle(color: theme.uiText)),
              subtitle: Text(
                'الكلمات الملونة لها معنى في «كلمات القرآن» — انقرها لعرضه',
                style: TextStyle(
                    color: theme.uiText.withValues(alpha: 0.6), fontSize: 12),
              ),
              value: ref.watch(highlightGlossedProvider),
              activeThumbColor: theme.glossedText,
              onChanged: (v) =>
                  ref.read(highlightGlossedProvider.notifier).set(v),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading:
                  Icon(Icons.notifications_active_outlined, color: theme.marker),
              title: Text('تذكير الأذكار',
                  style: TextStyle(color: theme.uiText)),
              subtitle: Text(
                'تنبيه يومي بأذكار الصباح والمساء',
                style: TextStyle(
                    color: theme.uiText.withValues(alpha: 0.6), fontSize: 12),
              ),
              trailing: Icon(Icons.chevron_left,
                  color: theme.uiText.withValues(alpha: 0.5)),
              onTap: () => showRemindersSheet(context, ref),
            ),
            const SizedBox(height: 8),
            Builder(builder: (context) {
              final page = ref.watch(currentPageProvider);
              final pct = (page / 604 * 100).round();
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.frameFill,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.frame),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'ختمتي: الصفحة ${toArabicDigits(page)} من ٦٠٤ '
                      '(${toArabicDigits(pct)}٪)',
                      style: TextStyle(color: theme.uiText, fontSize: 14),
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: page / 604,
                        minHeight: 6,
                        color: theme.marker,
                        backgroundColor: theme.paper,
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 4),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(
                'المصادر والتراخيص',
                style: TextStyle(color: theme.uiText, fontSize: 14),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'النص القرآني وخطوط مجمع الملك فهد لطباعة المصحف الشريف '
                    '(برواية حفص عن عاصم) عبر quran.com وQUL.\n'
                    'معاني الكلمات: «كلمات القرآن تفسير وبيان» للشيخ حسنين '
                    'مخلوف — مشروع آيات، جامعة الملك سعود.\n'
                    'التفسير الميسر — مجمع الملك فهد، وتفسير ابن كثير.\n'
                    'التلاوات الصوتية: everyayah.com.\n'
                    'هذا التطبيق للاستخدام الشخصي، وجميع الحقوق لأصحابها.',
                    style: TextStyle(
                      color: theme.uiText.withValues(alpha: 0.75),
                      fontSize: 12,
                      height: 1.7,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
