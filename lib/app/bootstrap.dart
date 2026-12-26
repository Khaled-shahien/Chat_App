import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../firebase_options_dev.dart';
import '../core/local_backend.dart';
import '../core/retry_policy.dart';
import '../features/notifications/data/background_delivery.dart';
import '../features/settings/data/settings_store.dart';
import '../features/settings/presentation/settings_providers.dart';
import 'chat_app.dart';

/// Background pushes carry a `notification` block, which the OS displays itself; here we only
/// record delivery.
@pragma('vm:entry-point')
Future<void> _onBackgroundMessage(RemoteMessage message) =>
    recordBackgroundDelivery(message);

/// Cold-start sequence: error sinks first, then Firebase, then the widget tree.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  if (LocalBackend.enabled) {
    // Everything stays on this computer: no crash reports and no pushes either.
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(false);
    await FirebaseAuth.instance.useAuthEmulator(
      LocalBackend.host,
      LocalBackend.authPort,
    );
    FirebaseFirestore.instance.useFirestoreEmulator(
      LocalBackend.host,
      LocalBackend.firestorePort,
    );
  } else if (!kIsWeb) {
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      unawaited(
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true),
      );
      return true;
    };
    FirebaseMessaging.onBackgroundMessage(_onBackgroundMessage);
  }

  // Offline cache for conversations and messages (REALTIME_CHAT_ARCHITECTURE.md §8).
  FirebaseFirestore.instance.settings = FirebaseFirestore.instance.settings
      .copyWith(persistenceEnabled: true, cacheSizeBytes: 100 * 1024 * 1024);

  final saved = await SettingsStore.load();
  // Western digits everywhere, as in the rest of the app's numbers.
  DateFormat.useNativeDigitsByDefaultFor('ar', false);
  runApp(
    ProviderScope(
      retry: appRetry,
      overrides: [savedSettingsProvider.overrideWithValue(saved)],
      child: const ChatApp(),
    ),
  );
}
