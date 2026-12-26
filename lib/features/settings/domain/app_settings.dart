import 'package:flutter/material.dart' show Locale, ThemeMode;

/// The language of the app: the phone's, or one chosen here.
enum AppLanguage {
  system(null),
  english(Locale('en')),
  arabic(Locale('ar'));

  const AppLanguage(this.locale);

  final Locale? locale;
}

/// How the app looks on this phone. Kept on the phone, not in the account.
class AppSettings {
  const AppSettings({
    this.theme = ThemeMode.system,
    this.language = AppLanguage.system,
  });

  final ThemeMode theme;
  final AppLanguage language;

  AppSettings copyWith({ThemeMode? theme, AppLanguage? language}) =>
      AppSettings(
        theme: theme ?? this.theme,
        language: language ?? this.language,
      );

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.theme == theme &&
      other.language == language;

  @override
  int get hashCode => Object.hash(theme, language);
}

/// What a notification may show before the phone is unlocked. The `notify` function reads
/// `users/{uid}.settings.notificationPreview`; the names are the stored values.
enum NotificationPreview {
  full,
  senderOnly,
  generic;

  static NotificationPreview parse(Object? stored) =>
      values.asNameMap()[stored] ?? full;
}

abstract interface class NotificationPreviewRepository {
  Stream<NotificationPreview> watch(String uid);
  Future<void> set(String uid, NotificationPreview preview);
}
