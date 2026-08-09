import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/settings/settings_providers.dart';
import 'features/reader/reader_screen.dart';

/// جذر التطبيق: عربي بالكامل، اتجاه من اليمين إلى اليسار.
class QuranApp extends ConsumerWidget {
  const QuranApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mushafTheme = ref.watch(mushafThemeProvider);

    return MaterialApp(
      title: 'المصحف',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        brightness: mushafTheme.brightness,
        colorScheme: ColorScheme.fromSeed(
          brightness: mushafTheme.brightness,
          seedColor: const Color(0xFF7D5A3C),
          surface: mushafTheme.paper,
        ),
        scaffoldBackgroundColor: mushafTheme.paper,
      ),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: const ReaderScreen(),
    );
  }
}
