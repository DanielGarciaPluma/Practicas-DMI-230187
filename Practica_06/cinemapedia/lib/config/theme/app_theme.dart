import 'package:flutter/material.dart';

class AppTheme {
  ThemeData getTheme() => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorSchemeSeed: const Color(0xFFE9B44C),
    scaffoldBackgroundColor: const Color(0xFF101218),
  );
}
