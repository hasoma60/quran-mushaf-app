import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/settings/settings_providers.dart';
import 'azkar_providers.dart';
import 'azkar_reminders.dart';
import 'azkar_utils.dart';

/// ورقة إعدادات تذكير الأذكار (الصباح/المساء).
Future<void> showRemindersSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: ref.read(mushafThemeProvider).paper,
    isScrollControlled: true,
    useSafeArea: true,
    constraints:
        BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const RemindersSheet(),
  );
}

class RemindersSheet extends ConsumerWidget {
  const RemindersSheet({super.key});

  Future<void> _syncSchedules(WidgetRef ref) =>
      AzkarReminders.sync(
          ref.read(sharedPrefsProvider), ref.read(azkarDbProvider));

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref, {
    required bool value,
    required void Function(bool) setEnabled,
  }) async {
    if (value) {
      final granted = await AzkarReminders.requestPermission();
      if (!granted) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('فعّل الإشعارات من إعدادات النظام أولًا'),
            duration: Duration(seconds: 3),
          ));
        }
        return;
      }
    }
    setEnabled(value);
    await _syncSchedules(ref);
  }

  Future<void> _pickTime(
    BuildContext context,
    WidgetRef ref, {
    required int minutes,
    required void Function(int) setMinutes,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    if (picked == null) return;
    setMinutes(picked.hour * 60 + picked.minute);
    await _syncSchedules(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(mushafThemeProvider);
    final morningOn = ref.watch(morningReminderEnabledProvider);
    final morningMin = ref.watch(morningReminderMinutesProvider);
    final eveningOn = ref.watch(eveningReminderEnabledProvider);
    final eveningMin = ref.watch(eveningReminderMinutesProvider);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.frame,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: Text(
                'إعدادات التذكير',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: theme.uiText,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                'تنبيه يومي بأذكار الصباح والمساء',
                style: TextStyle(
                  fontSize: 13,
                  color: theme.uiText.withValues(alpha: 0.6),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _ReminderBlock(
              title: 'أذكار الصباح',
              icon: Icons.wb_sunny_outlined,
              enabled: morningOn,
              minutes: morningMin,
              onToggle: (v) => _toggle(context, ref,
                  value: v,
                  setEnabled: (b) => ref
                      .read(morningReminderEnabledProvider.notifier)
                      .set(b)),
              onPickTime: () => _pickTime(context, ref,
                  minutes: morningMin,
                  setMinutes: (m) => ref
                      .read(morningReminderMinutesProvider.notifier)
                      .set(m)),
            ),
            const Divider(height: 24),
            _ReminderBlock(
              title: 'أذكار المساء',
              icon: Icons.nights_stay_outlined,
              enabled: eveningOn,
              minutes: eveningMin,
              onToggle: (v) => _toggle(context, ref,
                  value: v,
                  setEnabled: (b) => ref
                      .read(eveningReminderEnabledProvider.notifier)
                      .set(b)),
              onPickTime: () => _pickTime(context, ref,
                  minutes: eveningMin,
                  setMinutes: (m) => ref
                      .read(eveningReminderMinutesProvider.notifier)
                      .set(m)),
            ),
            const SizedBox(height: 8),
            Text(
              'قد يتأخر التنبيه دقائق قليلة توفيرًا للبطارية.',
              style: TextStyle(
                fontSize: 12,
                color: theme.uiText.withValues(alpha: 0.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReminderBlock extends ConsumerWidget {
  const _ReminderBlock({
    required this.title,
    required this.icon,
    required this.enabled,
    required this.minutes,
    required this.onToggle,
    required this.onPickTime,
  });

  final String title;
  final IconData icon;
  final bool enabled;
  final int minutes;
  final ValueChanged<bool> onToggle;
  final VoidCallback onPickTime;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(mushafThemeProvider);
    return Column(
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeThumbColor: theme.marker,
          secondary: Icon(icon, color: theme.marker),
          title: Text(title,
              style: TextStyle(fontSize: 16, color: theme.uiText)),
          value: enabled,
          onChanged: onToggle,
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          enabled: enabled,
          leading: const SizedBox(width: 24),
          title: Text(
            'وقت التذكير',
            style: TextStyle(
              fontSize: 15,
              color: theme.uiText.withValues(alpha: enabled ? 1 : 0.4),
            ),
          ),
          trailing: Text(
            formatReminderTime(minutes),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: enabled
                  ? theme.marker
                  : theme.uiText.withValues(alpha: 0.4),
            ),
          ),
          onTap: enabled ? onPickTime : null,
        ),
      ],
    );
  }
}
