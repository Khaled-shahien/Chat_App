import 'package:flutter/material.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/app_settings.dart';

/// Reads and writes [AppSettings] on this phone. Unknown values read as the default.
abstract final class SettingsStore {
  static const _theme = 'settings.theme';
  static const _language = 'settings.language';

  static Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return AppSettings(
      theme:
          ThemeMode.values.asNameMap()[prefs.getString(_theme)] ??
          ThemeMode.system,
      language:
          AppLanguage.values.asNameMap()[prefs.getString(_language)] ??
          AppLanguage.system,
    );
  }

  static Future<void> save(AppSettings s) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_theme, s.theme.name);
    await prefs.setString(_language, s.language.name);
  }
}
