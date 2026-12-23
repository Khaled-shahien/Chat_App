// The fakes stand in for Firestore classes that are marked as sealed.
// ignore_for_file: subtype_of_sealed_class
import 'dart:async';

import 'package:chat/features/notifications/data/push_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Doc extends Fake implements DocumentReference<Map<String, dynamic>> {
  _Doc(this.path, this.writes);

  @override
  final String path;
  final List<(String, Object?)> writes;

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) async =>
      writes.add((path, data['fcmToken']));
}

class _Firestore extends Fake implements FirebaseFirestore {
  final writes = <(String, Object?)>[];

  @override
  DocumentReference<Map<String, dynamic>> doc(String documentPath) =>
      _Doc(documentPath, writes);
}

class _Settings extends Fake implements NotificationSettings {
  @override
  AuthorizationStatus get authorizationStatus => AuthorizationStatus.authorized;
}

class _Messaging extends Fake implements FirebaseMessaging {
  final refresh = StreamController<String>.broadcast(sync: true);
  String? token;

  @override
  Stream<String> get onTokenRefresh => refresh.stream;

  @override
  Future<NotificationSettings> requestPermission({
    bool alert = true,
    bool announcement = false,
    bool badge = true,
    bool carPlay = false,
    bool criticalAlert = false,
    bool provisional = false,
    bool sound = true,
    bool providesAppNotificationSettings = false,
  }) async => _Settings();

  @override
  Future<String?> getToken({
    String? vapidKey,
    String? serviceWorkerScriptPath,
  }) async =>
      token ??
      (throw FirebaseException(
        plugin: 'firebase_messaging',
        code: 'unknown',
        message: 'SERVICE_NOT_AVAILABLE',
      ));
}

class _Local extends Fake implements FlutterLocalNotificationsPlugin {}

void main() {
  late _Firestore db;
  late _Messaging messaging;
  late PushService service;

  setUp(() {
    SharedPreferences.setMockInitialValues({'device_id': 'phone'});
    db = _Firestore();
    messaging = _Messaging();
    service = PushService(db, messaging, _Local(), supported: true);
  });

  test('signing in saves the token of this device', () async {
    messaging.token = 'token-1';
    await service.register('me');
    expect(db.writes, [('users/me/devices/phone', 'token-1')]);
  });

  test('a token that is not ready at sign-in is saved when it comes', () async {
    await service.register('me');
    expect(db.writes, isEmpty);

    messaging.refresh.add('token-2');
    await pumpEventQueue();
    expect(db.writes, [('users/me/devices/phone', 'token-2')]);
  });

  test('opening a chat works without a token', () async {
    await service.register('me');
    await service.setActiveConversation('chat');
    expect(db.writes, isEmpty);
  });
}
