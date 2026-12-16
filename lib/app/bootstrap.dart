import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../firebase_options_dev.dart';
import '../core/retry_policy.dart';
import '../features/notifications/data/background_delivery.dart';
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

  if (!kIsWeb) {
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      unawaited(
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true),
      );
      return true;
    };
  }

  if (!kIsWeb) FirebaseMessaging.onBackgroundMessage(_onBackgroundMessage);

  // Offline cache for conversations and messages (REALTIME_CHAT_ARCHITECTURE.md §8).
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: 100 * 1024 * 1024,
  );

  runApp(const ProviderScope(retry: appRetry, child: ChatApp()));
}
