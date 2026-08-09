import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quran_app/core/settings/settings_providers.dart';
import 'package:quran_app/features/search/search_providers.dart';
import 'package:quran_app/features/settings/settings_sheet.dart';

void main() {
  testWidgets('settings sheet renders Arabic RTL with theme presets',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
        child: const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: SettingsSheet()),
          ),
        ),
      ),
    );

    expect(find.text('إعدادات العرض'), findsOneWidget);
    expect(find.text('المصحف'), findsOneWidget);
    expect(find.text('ليلي'), findsOneWidget);

    final context = tester.element(find.byType(SettingsSheet));
    expect(Directionality.of(context), TextDirection.rtl);
  });

  test('FTS query builder adds prefix to last token', () {
    expect(buildFtsQuery('السماء انشقت'), '"السماء" "انشقت"*');
    expect(buildFtsQuery('الرحمن'), '"الرحمن"*');
    expect(buildFtsQuery(''), '');
  });
}
