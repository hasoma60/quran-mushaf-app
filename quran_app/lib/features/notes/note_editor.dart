import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/db_providers.dart';
import '../../core/db/user_db.dart';
import '../../core/settings/settings_providers.dart';

/// محرر ملاحظة على آية: إنشاء أو تعديل أو حذف.
Future<void> showNoteEditor(
  BuildContext context,
  WidgetRef ref,
  int ayahId, {
  Note? existing,
}) async {
  final theme = ref.read(mushafThemeProvider);
  final controller = TextEditingController(text: existing?.body ?? '');
  final userDb = ref.read(userDbProvider);

  await showDialog<void>(
    context: context,
    builder: (context) => Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        backgroundColor: theme.paper,
        title: Text(
          existing == null ? 'إضافة ملاحظة' : 'تعديل الملاحظة',
          style: TextStyle(color: theme.uiText),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 6,
          minLines: 3,
          textDirection: TextDirection.rtl,
          style: TextStyle(color: theme.uiText, fontSize: 16, height: 1.6),
          decoration: InputDecoration(
            hintText: 'اكتب ملاحظتك هنا...',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        actions: [
          if (existing != null)
            TextButton(
              onPressed: () async {
                await userDb.deleteNote(existing.id);
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('حذف', style: TextStyle(color: Colors.red)),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () async {
              final body = controller.text.trim();
              if (body.isNotEmpty) {
                await userDb.upsertNote(
                  id: existing?.id,
                  ayahId: ayahId,
                  body: body,
                );
              }
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    ),
  );
}
