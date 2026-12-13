import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase_providers.dart';
import '../data/push_service.dart';

final pushServiceProvider = Provider<PushService>((ref) {
  final service = PushService(
    ref.watch(firestoreProvider),
    FirebaseMessaging.instance,
    FlutterLocalNotificationsPlugin(),
  );
  ref.onDispose(service.dispose);
  return service;
});
