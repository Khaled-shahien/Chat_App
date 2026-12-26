import 'dart:async';
import 'dart:io' show Platform;
import 'dart:ui' show Locale;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../l10n/gen/app_localizations.dart';

/// Android channels referenced by the `notify` Edge Function (`channel_id`).
List<AndroidNotificationChannel> _channels(AppLocalizations l) => [
  AndroidNotificationChannel(
    'messages',
    l.channelMessages,
    description: l.channelMessagesNote,
    importance: Importance.high,
  ),
  AndroidNotificationChannel(
    'groups',
    l.channelGroups,
    description: l.channelGroupsNote,
    importance: Importance.high,
  ),
  AndroidNotificationChannel(
    'mentions',
    l.channelMentions,
    description: l.channelMentionsNote,
    importance: Importance.max,
  ),
];

// FCM registration tokens are still what FCM HTTP v1 `message.token` (used by the `notify`
// Edge Function) targets. The newer register()/onRegistered API yields an installation id
// with a different send path; migrating needs a matching server change, so the token
// API is kept deliberately.
// ignore_for_file: deprecated_member_use

/// White shape for the status bar; the launcher icon would show as a plain square.
const _statusBarIcon = '@drawable/ic_stat_chat';

/// Registers this device's FCM token, keeps it fresh, shows foreground pushes and routes
/// taps to the right conversation.
class PushService {
  PushService(
    this._db,
    this._messaging,
    this._local, {
    bool enabled = true,
    @visibleForTesting bool? supported,
  }) : _supported =
           supported ??
           (enabled && !kIsWeb && (Platform.isAndroid || Platform.isIOS));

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
    unawaited(finishSignOut());
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_statusBarIcon),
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
    await _createChannels();

    _fgSub = FirebaseMessaging.onMessage.listen(_showForeground);
    _openSub = FirebaseMessaging.onMessageOpenedApp.listen(_routeTap);
    final initial = await _messaging.getInitialMessage();
    if (initial != null) return _routeTap(initial);
    // Notifications shown by the app itself (it was open) are not known to FCM: tapping one
    // after the app was closed starts the app through the local plugin.
    final launch = await _local.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      if (launch?.notificationResponse?.payload case final id?
          when id.isNotEmpty) {
        _taps.add(id);
      }
    }
  }

  AppLocalizations _texts = lookupAppLocalizations(const Locale('en'));

  /// The language on screen: for the names of the channels in the phone's settings, and for
  /// the words the server puts in notifications ("Photo", "New message").
  Future<void> setTexts(AppLocalizations texts) async {
    if (texts.localeName == _texts.localeName) return;
    _texts = texts;
    if (!_supported) return;
    await _createChannels();
    if (_uid != null && _deviceId != null && !await _tokenIsStale()) {
      await _saveCurrentToken();
    }
  }

  /// Making a channel that exists again only renames it; what the person set stays.
  Future<void> _createChannels() async {
    final android = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    for (final c in _channels(_texts)) {
      await android?.createNotificationChannel(c);
    }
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
    // Never save a token that the account before this one still has on the server.
    if (await _dropStaleToken()) await _saveCurrentToken();
  }

  /// Ends a sign-out that could not reach the server: until its token is dropped, this phone
  /// keeps getting the old account's messages. Called when the app starts and comes back.
  Future<void> finishSignOut() async {
    if (!_supported || !await _tokenIsStale()) return;
    if (await _dropStaleToken() && _uid != null) await _saveCurrentToken();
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
  ///
  /// The token itself is dropped too: when the server cannot be reached, the device entry of
  /// the old account stays, and its pushes would reach whoever signs in here next.
  Future<void> unregister() async {
    await _tokenSub?.cancel();
    _tokenSub = null;
    final uid = _uid;
    final deviceId = _deviceId;
    _uid = null;
    if (uid == null || deviceId == null) return;
    final prefs = await SharedPreferences.getInstance();
    // Kept until the token is really gone, so the next sign-in finishes the job.
    await prefs.setBool(_staleTokenKey, true);
    await Future.wait([
      _db
          .doc('users/$uid/devices/$deviceId')
          .delete()
          .catchError((Object _) {}),
      _dropStaleToken(),
    ]);
  }

  static const _staleTokenKey = 'push_token_of_signed_out_account';

  Future<bool> _tokenIsStale() async =>
      (await SharedPreferences.getInstance()).getBool(_staleTokenKey) ?? false;

  /// True when no token of a signed-out account is left on this device.
  Future<bool> _dropStaleToken() async {
    if (!await _tokenIsStale()) return true;
    try {
      await _messaging.deleteToken();
      await (await SharedPreferences.getInstance()).remove(_staleTokenKey);
      return true;
    } catch (_) {
      // Offline or no Play services: tried again by [finishSignOut].
      return false;
    }
  }

  /// The chat on screen (null when none): its pushes are not shown while the app is in front.
  ///
  /// This stays on the device. It used to be written to the server, which then skipped the push;
  /// after a crash or a lost connection it stayed set, and the chat had no notifications at all.
  void setActiveConversation(String? conversationId) =>
      _activeConversationId = conversationId;

  Future<void> _writeToken(String token) async {
    final uid = _uid;
    final deviceId = _deviceId;
    if (uid == null || deviceId == null) return;
    await _db
        .doc('users/$uid/devices/$deviceId')
        .set({
          'fcmToken': token,
          'platform': Platform.isAndroid ? 'android' : 'ios',
          'locale': _texts.localeName,
          // Clears what older versions of the app may have left there.
          'activeConversationId': null,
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
    final channels = _channels(_texts);
    await _local.show(
      id: cid.hashCode,
      title: n.title,
      body: n.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel,
          channels
              .firstWhere((c) => c.id == channel, orElse: () => channels.first)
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
