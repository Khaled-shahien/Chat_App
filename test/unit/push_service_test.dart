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
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) async {
    writes.add((path, data['fcmToken']));
    last = data;
  }

  /// Like the real one without a connection: it never answers.
  @override
  Future<void> delete() {
    writes.add((path, 'deleted'));
    return offline ? Completer<void>().future : Future.value();
  }

  static bool offline = false;
  static Map<String, dynamic>? last;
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
  int dropped = 0;
  Object? dropError;

  @override
  Future<void> deleteToken() async {
    if (dropError != null) throw dropError!;
    dropped++;
    // Like the real one: the next token is a new one.
    token = 'fresh-$dropped';
  }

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
    _Doc.offline = false;
    _Doc.last = null;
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

  test('the chat on screen stays on this device', () async {
    messaging.token = 'token-1';
    await service.register('me');
    service.setActiveConversation('chat');
    await pumpEventQueue();
    // Written once, at sign-in. A chat id on the server would silence that chat after a crash.
    expect(db.writes, hasLength(1));
    expect(_Doc.last, containsPair('activeConversationId', null));
  });

  group('signing out', () {
    test('removes this device and its token', () async {
      messaging.token = 'token-1';
      await service.register('me');
      await service.unregister();
      expect(db.writes.last, ('users/me/devices/phone', 'deleted'));
      expect(messaging.dropped, 1);
    });

    test('without a connection, the token is dropped when the app is opened '
        'with one', () async {
      messaging.token = 'token-1';
      await service.register('me');
      _Doc.offline = true;
      messaging.dropError = Exception('offline');
      unawaited(service.unregister());
      await pumpEventQueue();
      await service.finishSignOut();
      expect(messaging.dropped, 0);

      messaging.dropError = null;
      // Started again, still signed out.
      final next = PushService(db, messaging, _Local(), supported: true);
      await next.finishSignOut();
      expect(messaging.dropped, 1);
      await next.finishSignOut();
      expect(messaging.dropped, 1);
    });

    test('a token that could not be dropped is dropped before the next account '
        'signs in', () async {
      messaging
        ..token = 'token-1'
        ..dropError = Exception('offline');
      await service.register('me');
      await service.unregister();
      expect(messaging.dropped, 0);

      // Still no luck: the old token must not be saved for the next account.
      await service.register('other');
      expect(db.writes.where((w) => w.$1.contains('/other/')), isEmpty);

      messaging.dropError = null;
      await service.finishSignOut();
      expect(messaging.dropped, 1);
      expect(db.writes.last, ('users/other/devices/phone', 'fresh-1'));
      await service.register('other');
      expect(messaging.dropped, 1);
    });
  });
}
