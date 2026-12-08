import 'package:flutter/material.dart';

import 'package:cinemapedia/config/router/app_router.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'package:cinemapedia/config/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:cinemapedia/cinema/language.dart';

Future<void> main() async {
  await dotenv.load(fileName: '.env');

  runApp(const ProviderScope(child: MainApp()));
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: selectedLanguage,
      builder: (context, language, _) => MaterialApp.router(
        routerConfig: appRouter,
        debugShowCheckedModeBanner: false,
        theme: AppTheme().getTheme(),
        locale: Locale.fromSubtags(
          languageCode: language.split('-').first,
          countryCode: language.split('-').last,
        ),
        supportedLocales: const [
          Locale('es', 'MX'),
          Locale('en', 'US'),
          Locale('de', 'DE'),
          Locale('zh', 'CN'),
          Locale('ar', 'EG'),
        ],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
      ),
    );
  }
}
