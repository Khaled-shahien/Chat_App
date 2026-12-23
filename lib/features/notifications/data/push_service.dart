import 'dart:async';
import 'dart:io' show Platform;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// Android channels referenced by the `notify` Edge Function (`channel_id`).
const _channels = [
  AndroidNotificationChannel(
    'messages',
    'Messages',
    description: 'New messages in private chats',
    importance: Importance.high,
  ),
  AndroidNotificationChannel(
    'groups',
    'Group messages',
    description: 'New messages in groups',
    importance: Importance.high,
  ),
  AndroidNotificationChannel(
    'mentions',
    'Mentions',
    description: 'When someone mentions you',
    importance: Importance.max,
  ),
];

// FCM registration tokens are still what FCM HTTP v1 `message.token` (used by the `notify`
// Edge Function) targets. The newer register()/onRegistered API yields an installation id
// with a different send path; migrating needs a matching server change, so the token
// API is kept deliberately.
// ignore_for_file: deprecated_member_use

/// Registers this device's FCM token, keeps it fresh, shows foreground pushes and routes
/// taps to the right conversation.
class PushService {
  PushService(
    this._db,
    this._messaging,
    this._local, {
    @visibleForTesting bool? supported,
  }) : _supported =
           supported ?? (!kIsWeb && (Platform.isAndroid || Platform.isIOS));

  final FirebaseFirestore _db;
  final FirebaseMessaging _messaging;
  final FlutterLocalNotificationsPlugin _local;

  final _taps = StreamController<String>.broadcast();
  StreamSubscription<String>? _tokenSub;
  StreamSubscription<RemoteMessage>? _fgSub;
  StreamSubscription<RemoteMessage>? _openSub;
  String? _uid;
  String? _deviceId;
  String? _activeConversationId;

  /// Conversation ids the user opened from a notification.
  Stream<String> get conversationTaps => _taps.stream;

  final bool _supported;

  Future<void> init() async {
    if (!_supported) return;
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) {
        if (r.payload case final id? when id.isNotEmpty) _taps.add(id);
      },
    );
    final android = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    for (final c in _channels) {
      await android?.createNotificationChannel(c);
    }

    _fgSub = FirebaseMessaging.onMessage.listen(_showForeground);
    _openSub = FirebaseMessaging.onMessageOpenedApp.listen(_routeTap);
    final initial = await _messaging.getInitialMessage();
    if (initial != null) _routeTap(initial);
  }

  /// Called after sign-in: asks permission (Android 13+/iOS) and stores the token.
  Future<void> register(String uid) async {
    if (!_supported) return;
    _uid = uid;
    final settings = await _messaging.requestPermission();
    if (settings.authorizationStatus == AuthorizationStatus.denied) return;
    _deviceId ??= await _loadDeviceId();
    await _tokenSub?.cancel();
    // Listen first: a token that is not available yet arrives here later.
    _tokenSub = _messaging.onTokenRefresh.listen(_writeToken);
    await _saveCurrentToken();
  }

  /// FCM cannot always give a token (no network, no Play services). The user
  /// can still sign in and chat without one, so this is not an error.
  Future<void> _saveCurrentToken() async {
    final String? token;
    try {
      token = await _messaging.getToken();
    } on FirebaseException {
      return;
    }
    if (token != null) await _writeToken(token);
  }

  /// Called before sign-out so this device stops receiving the user's pushes.
  Future<void> unregister() async {
    await _tokenSub?.cancel();
    _tokenSub = null;
    final uid = _uid;
    final deviceId = _deviceId;
    _uid = null;
    if (uid == null || deviceId == null) return;
    await _db
        .doc('users/$uid/devices/$deviceId')
        .delete()
        .catchError((Object _) {});
  }

  /// Suppresses server pushes for the conversation on screen (null when none).
  Future<void> setActiveConversation(String? conversationId) async {
    _activeConversationId = conversationId;
    final uid = _uid;
    final deviceId = _deviceId;
    if (uid == null || deviceId == null) return;
    await _saveCurrentToken();
  }

  Future<void> _writeToken(String token) async {
    final uid = _uid;
    final deviceId = _deviceId;
    if (uid == null || deviceId == null) return;
    await _db
        .doc('users/$uid/devices/$deviceId')
        .set({
          'fcmToken': token,
          'platform': Platform.isAndroid ? 'android' : 'ios',
          'activeConversationId': _activeConversationId,
          'updatedAt': FieldValue.serverTimestamp(),
        })
        .catchError((Object _) {});
  }

  Future<String> _loadDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('device_id') ??
        await () async {
          final id = const Uuid().v4();
          await prefs.setString('device_id', id);
          return id;
        }();
  }

  void _routeTap(RemoteMessage m) {
    if (m.data['conversationId'] case final String id) _taps.add(id);
  }

  Future<void> _showForeground(RemoteMessage m) async {
    final n = m.notification;
    final cid = m.data['conversationId'] as String?;
    if (n == null || cid == null || cid == _activeConversationId) return;
    final channel = m.notification?.android?.channelId ?? 'messages';
    await _local.show(
      id: cid.hashCode,
      title: n.title,
      body: n.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel,
          _channels
              .firstWhere((c) => c.id == channel, orElse: () => _channels.first)
              .name,
          tag: cid,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(threadIdentifier: cid),
      ),
      payload: cid,
    );
  }

  Future<void> dispose() async {
    await _tokenSub?.cancel();
    await _fgSub?.cancel();
    await _openSub?.cancel();
    await _taps.close();
  }
}
