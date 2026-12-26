import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase_providers.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/firestore_notification_preview_repository.dart';
import '../data/settings_store.dart';
import '../domain/app_settings.dart';

/// What was saved, read before the first frame so the app never starts in the wrong language
/// or theme.
final savedSettingsProvider = Provider<AppSettings>(
  (ref) => const AppSettings(),
);

class AppSettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.watch(savedSettingsProvider);

  void change(AppSettings next) {
    if (next == state) return;
    state = next;
    unawaited(SettingsStore.save(next).catchError((Object _) {}));
  }
}

final appSettingsProvider = NotifierProvider<AppSettingsNotifier, AppSettings>(
  AppSettingsNotifier.new,
);

/// The languages of the phone, in the person's order.
class SystemLocales extends Notifier<List<Locale>> {
  @override
  List<Locale> build() => _phone;

  static List<Locale> get _phone =>
      WidgetsBinding.instance.platformDispatcher.locales;

  void changed(List<Locale>? locales) => state = locales ?? _phone;
}

final systemLocalesProvider = NotifierProvider<SystemLocales, List<Locale>>(
  SystemLocales.new,
);

/// The language on screen.
final localeProvider = Provider<Locale>(
  (ref) =>
      ref.watch(appSettingsProvider.select((s) => s.language.locale)) ??
      basicLocaleListResolution(
        ref.watch(systemLocalesProvider),
        AppLocalizations.supportedLocales,
      ),
);

/// Texts for providers, which have no `BuildContext`.
final textsProvider = Provider<AppLocalizations>(
  (ref) => lookupAppLocalizations(ref.watch(localeProvider)),
);

final notificationPreviewRepositoryProvider =
    Provider<NotificationPreviewRepository>(
      (ref) =>
          FirestoreNotificationPreviewRepository(ref.watch(firestoreProvider)),
    );

/// What my notifications show ([NotificationPreview.full] until loaded otherwise).
final notificationPreviewProvider = StreamProvider<NotificationPreview>(
  (ref) => ref
      .watch(notificationPreviewRepositoryProvider)
      .watch(ref.watch(currentUidProvider)),
);
