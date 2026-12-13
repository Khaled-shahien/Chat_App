import 'package:flutter/material.dart';

/// Phase 3 placeholder tokens; the full design system lands in Phase 10.
abstract final class AppTheme {
  static const _seed = Color(0xFF0E7C66);

  static ThemeData light() => ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: _seed),
        useMaterial3: true,
      );

  static ThemeData dark() => ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: _seed, brightness: Brightness.dark),
        useMaterial3: true,
      );
}
