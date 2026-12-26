import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase_providers.dart';
import '../../../core/local_backend.dart';
import '../data/push_service.dart';

final pushServiceProvider = Provider<PushService>((ref) {
  final service = PushService(
    ref.watch(firestoreProvider),
    FirebaseMessaging.instance,
    FlutterLocalNotificationsPlugin(),
    enabled: !LocalBackend.enabled,
  );
  ref.onDispose(service.dispose);
  return service;
});
