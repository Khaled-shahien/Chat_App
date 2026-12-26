import 'dart:async';

import 'package:chat/app/chat_app.dart';
import 'package:chat/app/router.dart';
import 'package:chat/core/retry_policy.dart';
import 'package:chat/features/auth/domain/auth_repository.dart';
import 'package:chat/features/auth/presentation/auth_providers.dart';
import 'package:chat/features/chat/data/notify_client.dart';
import 'package:chat/features/chat/domain/hidden.dart';
import 'package:chat/features/chat/domain/message.dart';
import 'package:chat/features/chat/domain/message_repository.dart';
import 'package:chat/features/chat/domain/starred.dart';
import 'package:chat/features/chat/presentation/chat_providers.dart';
import 'package:chat/features/conversations/domain/conversation.dart';
import 'package:chat/features/conversations/domain/conversation_repository.dart';
import 'package:chat/features/conversations/domain/read_receipts.dart';
import 'package:chat/features/conversations/presentation/conversation_providers.dart';
import 'package:chat/features/notifications/data/push_service.dart';
import 'package:chat/features/notifications/presentation/push_providers.dart';
import 'package:chat/features/presence/domain/presence.dart';
import 'package:chat/features/presence/domain/presence_repository.dart';
import 'package:chat/features/presence/presentation/presence_providers.dart';
import 'package:chat/features/profile/domain/profile.dart';
import 'package:chat/features/profile/domain/profile_repository.dart';
import 'package:chat/features/profile/presentation/profile_providers.dart';
import 'package:chat/features/safety/domain/safety.dart';
import 'package:chat/features/safety/domain/safety_repository.dart';
import 'package:chat/features/safety/presentation/safety_providers.dart';
import 'package:chat/features/settings/data/settings_store.dart';
import 'package:chat/features/settings/domain/app_settings.dart';
import 'package:chat/features/settings/presentation/settings_providers.dart';
import 'package:chat/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A value that listeners get at once and again on every change; [fail] sends an error instead.
class Live<T> {
  Live(this._value);

  T _value;
  Object? _error;
  final _changes = StreamController<void>.broadcast(sync: true);

  T get value => _value;
  set value(T next) {
    _value = next;
    _error = null;
    _changes.add(null);
  }

  void fail(Object error) {
    _error = error;
    _changes.add(null);
  }

  Stream<R> map<R>(R Function(T value) read) {
    late final StreamController<R> out;
    StreamSubscription<void>? sub;
    void send() =>
        _error == null ? out.add(read(_value)) : out.addError(_error!);
    out = StreamController<R>(
      onListen: () {
        send();
        sub = _changes.stream.listen((_) => send());
      },
      onCancel: () => sub?.cancel(),
    );
    return out.stream;
  }
}

/// The whole backend in memory: enough for the real screens to run on.
class FakeChat {
  FakeChat({this.me = 'me'});

  final String me;
  final calls = <String>[];

  late final auth = Live<AuthUser?>(AuthUser(uid: me, email: 'me@test.local'));
  late final profiles = Live<Map<String, Profile>>({
    me: Profile(uid: me, displayName: 'Mona Adel', username: 'mona'),
    'sara': const Profile(
      uid: 'sara',
      displayName: 'Sara Ali',
      username: 'sara',
    ),
    'omar': const Profile(
      uid: 'omar',
      displayName: 'Omar Nabil',
      username: 'omar',
    ),
  });

  /// Whose profile was asked for: each one is a read on the server.
  final loadedProfiles = <String>{};

  /// Someone called [name] with an account.
  void addPerson(String uid, String name) => profiles.value = {
    ...profiles.value,
    uid: Profile(uid: uid, displayName: name, username: uid),
  };

  final conversations = Live<Map<String, Conversation>>({});
  final members = Live<Map<String, List<MemberState>>>({});
  final messages = Live<Map<String, List<Message>>>({});
  final blocked = Live<Set<String>>({});

  /// Ids of messages I deleted for me.
  final hidden = Live<Set<String>>({});
  final typing = Live<Map<String, int>>({});
  final presence = Live<Map<String, Presence>>({});

  /// When set, sending and other writes answer with this error.
  Object? writeError;

  late final conversationRepo = _Conversations(this);
  late final messageRepo = _Messages(this);
  final push = _Push();
  final previews = _Previews();
  late final notify = _Notify(this);

  static final now = DateTime.now();

  /// A direct chat with [other] and these [texts], oldest first, written by [other].
  String addDirect(String other, {List<String> texts = const []}) {
    final id = Conversation.directId(me, other);
    _add(
      Conversation(
        id: id,
        type: ConversationType.direct,
        memberIds: ([me, other]..sort()),
        typingKey: 'typing_key_0123456789_$other',
        lastActivityAt: now,
      ),
      {me: 'member', other: 'member'},
    );
    for (final t in texts) {
      receive(id, other, t);
    }
    return id;
  }

  String addGroup({
    String id = 'g1',
    String name = 'Weekend trip',
    Map<String, String>? roles,
    GroupPermissions permissions = const GroupPermissions(),
    String? inviteCode,
    Duration ago = Duration.zero,
  }) {
    final all = roles ?? {me: 'owner', 'sara': 'member', 'omar': 'member'};
    _add(
      Conversation(
        id: id,
        type: ConversationType.group,
        memberIds: all.keys.toList(),
        typingKey: 'typing_key_0123456789_$id',
        name: name,
        ownerId: all.entries.where((e) => e.value == 'owner').firstOrNull?.key,
        permissions: permissions,
        inviteCode: inviteCode,
        lastActivityAt: now.subtract(ago),
      ),
      all,
    );
    return id;
  }

  /// Another admin changes the invite link of a group.
  void setInviteCode(String id, String code) {
    final c = conversations.value[id]!;
    conversations.value = {
      ...conversations.value,
      id: Conversation(
        id: id,
        type: c.type,
        memberIds: c.memberIds,
        typingKey: c.typingKey,
        name: c.name,
        ownerId: c.ownerId,
        permissions: c.permissions,
        inviteCode: code,
        lastActivityAt: c.lastActivityAt,
      ),
    };
  }

  void _add(Conversation c, Map<String, String> roles) {
    messages.value = {...messages.value, c.id: const []};
    members.value = {
      ...members.value,
      c.id: [
        for (final e in roles.entries)
          MemberState(conversationId: c.id, uid: e.key, role: e.value),
      ],
    };
    conversations.value = {...conversations.value, c.id: c};
  }

  var _next = 0;

  /// A new message from [from], newest first like the real query.
  Message receive(
    String cid,
    String from,
    String text, {
    MessageType type = MessageType.text,
    ReplyRef? replyTo,
    List<String> mentions = const [],
  }) {
    final m = Message(
      id: 'm${_next++}',
      senderId: from,
      type: type,
      text: text,
      createdAt: now.subtract(Duration(seconds: 300 - _next)),
      replyTo: replyTo,
    );
    put(cid, m);
    return m;
  }

  void put(String cid, Message m) => messages.value = {
    ...messages.value,
    cid: [
      m,
      for (final old in messages.value[cid] ?? const <Message>[])
        if (old.id != m.id) old,
    ],
  };

  void update(String cid, Conversation Function(Conversation c) change) =>
      conversations.value = {
        ...conversations.value,
        cid: change(conversations.value[cid]!),
      };

  List<dynamic> get overrides => [
    authRepositoryProvider.overrideWithValue(_Auth(this)),
    profileRepositoryProvider.overrideWithValue(_Profiles(this)),
    conversationRepositoryProvider.overrideWithValue(conversationRepo),
    messageRepositoryProvider.overrideWithValue(messageRepo),
    readReceiptsRepositoryProvider.overrideWithValue(_Receipts()),
    hiddenRepositoryProvider.overrideWithValue(_Hidden(this)),
    starRepositoryProvider.overrideWithValue(_Stars()),
    safetyRepositoryProvider.overrideWithValue(_Safety(this)),
    presenceRepositoryProvider.overrideWithValue(_Presence(this)),
    pushServiceProvider.overrideWithValue(push),
    notifyClientProvider.overrideWithValue(notify),
    notificationPreviewRepositoryProvider.overrideWithValue(previews),
  ];
}

/// Starts the real app on [chat], at [location] when given.
Future<ProviderContainer> pumpChatApp(
  WidgetTester tester,
  FakeChat chat, {
  String? location,
  Size size = const Size(390, 844),
  Map<String, Object> saved = const {},
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(saved);
  // Before the first frame, as in `bootstrap`.
  final settings = await SettingsStore.load();
  await tester.pumpWidget(
    ProviderScope(
      retry: appRetry,
      overrides: [
        ...chat.overrides,
        savedSettingsProvider.overrideWithValue(settings),
      ],
      child: const ChatApp(),
    ),
  );
  final container = ProviderScope.containerOf(
    tester.element(find.byType(ChatApp)),
  );
  await settle(tester);
  if (location != null) {
    unawaited(container.read(routerProvider).push(location));
    await settle(tester);
  }
  return container;
}

/// Lets streams answer and short animations end; `pumpAndSettle` would wait for a progress
/// circle for ever.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Puts the app in the background or back in front, through the states Android goes through.
void setInFront(WidgetTester tester, bool inFront) {
  for (final s
      in inFront
          ? const [
              AppLifecycleState.hidden,
              AppLifecycleState.inactive,
              AppLifecycleState.resumed,
            ]
          : const [
              AppLifecycleState.inactive,
              AppLifecycleState.hidden,
              AppLifecycleState.paused,
            ]) {
    tester.binding.handleAppLifecycleStateChanged(s);
  }
}

class _Auth implements AuthRepository {
  _Auth(this.c);
  final FakeChat c;

  @override
  Stream<AuthUser?> authStateChanges() => c.auth.map((v) => v);
  @override
  AuthUser? get currentUser => c.auth.value;
  @override
  Future<String> idToken() async => 'token';
  @override
  Future<void> signOut() async {
    c.calls.add('signOut');
    c.auth.value = null;
  }

  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('$i');
}

class _Profiles implements ProfileRepository {
  _Profiles(this.c);
  final FakeChat c;

  @override
  Stream<Profile?> watch(String uid) {
    c.loadedProfiles.add(uid);
    return c.profiles.map((v) => v[uid]);
  }

  @override
  Future<Profile?> get(String uid) async => c.profiles.value[uid];
  @override
  Future<List<Profile>> search(
    String query, {
    required String excludeUid,
  }) async => [
    for (final p in c.profiles.value.values)
      if (p.uid != excludeUid &&
          p.displayName.toLowerCase().contains(query.toLowerCase()))
        p,
  ];
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('$i');
}

class _Conversations implements ConversationRepository {
  _Conversations(this.c);
  final FakeChat c;

  /// Read marks in order, as `chat/newest message`.
  final reads = <String>[];
  final limits = <int>[];

  @override
  Stream<List<Conversation>> watchMine(String uid, {int limit = 50}) {
    limits.add(limit);
    return c.conversations.map((v) => v.values.take(limit).toList());
  }

  @override
  Stream<Conversation?> watch(String conversationId) =>
      c.conversations.map((v) => v[conversationId]);
  @override
  Stream<Map<String, MemberState>> watchMyStates(String uid) => c.members.map(
    (v) => {
      for (final e in v.entries)
        for (final m in e.value)
          if (m.uid == uid) e.key: m,
    },
  );
  @override
  Stream<List<MemberState>> watchMembers(String conversationId) =>
      c.members.map((v) => v[conversationId] ?? const []);
  @override
  Future<int> countUnread(
    String conversationId, {
    required String me,
    DateTime? since,
  }) async => (c.messages.value[conversationId] ?? const <Message>[])
      .where((m) => since == null || m.createdAt!.isAfter(since))
      .length;
  @override
  Future<void> markRead(
    String conversationId,
    String uid, {
    String? lastMessageId,
  }) async => reads.add('$conversationId/$lastMessageId');
  @override
  Future<String> openDirect({required String me, required String other}) async {
    if (c.writeError != null) throw c.writeError!;
    return c.addDirect(other);
  }

  @override
  Future<void> markDelivered(String conversationId, String uid) async {}
  @override
  Future<void> removeMember(
    String conversationId, {
    required String me,
    required String uid,
  }) async {
    if (c.writeError != null) throw c.writeError!;
    c.calls.add('remove $uid');
  }

  @override
  Future<void> setInviteCode(
    String conversationId, {
    required String me,
    String? code,
    String? previous,
  }) async => c.calls.add('invite $previous -> $code');
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('$i');
}

class _Messages implements MessageRepository {
  _Messages(this.c);
  final FakeChat c;
  final sent = <({String cid, String text, ReplyRef? replyTo})>[];
  final mentions = <List<String>>[];
  final edits = <String>[];

  @override
  Stream<List<Message>> watchLatest(
    String conversationId, {
    required int limit,
  }) => c.messages.map(
    (v) => (v[conversationId] ?? const <Message>[]).take(limit).toList(),
  );
  @override
  Stream<Message?> watchMessage(String conversationId, String messageId) =>
      c.messages.map(
        (v) => (v[conversationId] ?? const <Message>[])
            .where((m) => m.id == messageId)
            .firstOrNull,
      );
  @override
  Future<void> sendText({
    required String conversationId,
    required String senderId,
    required String messageId,
    required String text,
    ReplyRef? replyTo,
    List<String> mentions = const [],
  }) async {
    if (c.writeError != null) throw c.writeError!;
    sent.add((cid: conversationId, text: text, replyTo: replyTo));
    this.mentions.add(mentions);
    c.put(
      conversationId,
      Message(
        id: messageId,
        senderId: senderId,
        type: MessageType.text,
        text: text,
        replyTo: replyTo,
        mentions: mentions,
        createdAt: DateTime.now(),
      ),
    );
  }

  @override
  Future<void> editText({
    required String conversationId,
    required String messageId,
    required String text,
    required bool wasLast,
  }) async => edits.add(text);
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('$i');
}

class _Receipts implements ReadReceiptsRepository {
  @override
  Stream<bool> watchEnabled(String uid) => Live(true).map((v) => v);
  @override
  Stream<Map<String, DateTime>> watchPrivateReads(String uid) =>
      Live(const <String, DateTime>{}).map((v) => v);
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('$i');
}

class _Hidden implements HiddenRepository {
  _Hidden(this.c);
  final FakeChat c;

  @override
  Stream<Set<String>> watchIn(String uid, String conversationId) =>
      c.hidden.map((v) => v);
  @override
  Stream<Set<String>> watchAll(String uid) =>
      Live(const <String>{}).map((v) => v);
  @override
  Stream<Map<String, DateTime>> watchCleared(String uid) =>
      Live(const <String, DateTime>{}).map((v) => v);
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('$i');
}

class _Stars implements StarRepository {
  @override
  Stream<Set<String>> watchIn(String uid, String conversationId) =>
      Live(const <String>{}).map((v) => v);
  @override
  Stream<List<StarredRef>> watchAll(String uid) =>
      Live(const <StarredRef>[]).map((v) => v);
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('$i');
}

class _Safety implements SafetyRepository {
  _Safety(this.c);
  final FakeChat c;

  @override
  Stream<Set<String>> watchBlocked(String me) => c.blocked.map((v) => v);
  @override
  Future<void> report(Report report) async => c.calls.add('report');
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('$i');
}

class _Presence implements PresenceRepository {
  _Presence(this.c);
  final FakeChat c;

  @override
  Future<void> connect(String uid) async {}
  @override
  Future<void> disconnect() async => c.calls.add('presence off');
  @override
  Future<void> setActive(bool active) async {}
  @override
  Stream<Presence> watch(String uid) =>
      c.presence.map((v) => v[uid] ?? Presence.unknown);
  @override
  Future<void> syncBlocks(String me, Set<String> blocked) async {}
  @override
  Stream<PrivacySettings> watchPrivacy(String uid) =>
      Live(const PrivacySettings()).map((v) => v);
  @override
  Future<void> setTyping(
    String typingKey,
    String uid, {
    required bool typing,
  }) async {}
  @override
  Stream<Map<String, int>> watchTyping(String typingKey) =>
      c.typing.map((v) => v);
  @override
  Stream<int> serverTimeOffset() => Live(0).map((v) => v);
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('$i');
}

class _Push implements PushService {
  final taps = StreamController<String>.broadcast();

  /// Signing out without a connection: the server never answers.
  bool hangs = false;
  int unregistered = 0;

  @override
  Stream<String> get conversationTaps => taps.stream;
  @override
  Future<void> init() async {}
  @override
  Future<void> register(String uid) async {}
  @override
  Future<void> unregister() {
    unregistered++;
    return hangs ? Completer<void>().future : Future.value();
  }

  @override
  Future<void> finishSignOut() async {}
  @override
  Future<void> setTexts(AppLocalizations texts) async =>
      language = texts.localeName;
  String? language;
  @override
  void setActiveConversation(String? conversationId) {}
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('$i');
}

class _Previews implements NotificationPreviewRepository {
  final _stored = Live(NotificationPreview.full);

  NotificationPreview get stored => _stored.value;

  @override
  Stream<NotificationPreview> watch(String uid) => _stored.map((v) => v);
  @override
  Future<void> set(String uid, NotificationPreview preview) async =>
      _stored.value = preview;
}

class _Notify implements NotifyClient {
  _Notify(this.c);
  final FakeChat c;

  @override
  Future<bool> notify({
    required String conversationId,
    required String messageId,
  }) async => true;
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('$i');
}
