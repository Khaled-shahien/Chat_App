import 'dart:async';

import 'package:chat/app/router.dart';
import 'package:chat/features/auth/domain/auth_repository.dart';
import 'package:chat/features/auth/presentation/auth_providers.dart';
import 'package:chat/features/profile/domain/profile.dart';
import 'package:chat/features/profile/domain/profile_repository.dart';
import 'package:chat/features/profile/presentation/profile_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class SlowAuth implements AuthRepository {
  final ctl = StreamController<AuthUser?>.broadcast();

  @override
  Stream<AuthUser?> authStateChanges() => ctl.stream;
  @override
  AuthUser? get currentUser => null;
  @override
  Future<String> idToken() async => 't';
  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async {}
  @override
  Future<void> signUp({
    required String email,
    required String password,
  }) async {}
  @override
  Future<void> sendPasswordReset(String email) async {}
  @override
  Future<void> signOut() async {}
}

/// Like a Firestore document stream: silent until the document answers, then every new
/// subscriber gets the current value first.
class SlowProfiles implements ProfileRepository {
  final ctl = _Latest();

  @override
  Stream<Profile?> watch(String uid) => ctl.stream;
  @override
  Future<Profile?> get(String uid) async => null;
  @override
  Future<void> create({
    required String uid,
    required String displayName,
    required String username,
  }) async {}
  @override
  Future<void> setPhoto(String uid, {String? path}) async {}
  @override
  Future<void> updateDetails(
    String uid, {
    required String displayName,
    required String bio,
  }) async {}
  @override
  Future<List<Profile>> search(
    String query, {
    required String excludeUid,
  }) async => const [];
}

class _Latest {
  final _ctl = StreamController<Profile?>.broadcast();
  bool _has = false;
  Profile? _value;

  void add(Profile? v) {
    _has = true;
    _value = v;
    _ctl.add(v);
  }

  Stream<Profile?> get stream => Stream.multi((m) {
    if (_has) m.add(_value);
    final sub = _ctl.stream.listen(m.add);
    m.onCancel = sub.cancel;
  });
}

Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  late SlowAuth auth;
  late SlowProfiles profiles;
  late ProviderContainer c;

  setUp(() {
    auth = SlowAuth();
    profiles = SlowProfiles();
    c = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        profileRepositoryProvider.overrideWithValue(profiles),
      ],
    );
    // Same subscriptions the router makes at start-up, before auth has answered.
    c.listen(authStateProvider, (_, _) {});
    c.listen(myProfileProvider, (_, _) {});
  });
  tearDown(() => c.dispose());

  String? route([String at = Routes.splash]) => redirectFor(
    auth: c.read(authStateProvider),
    profile: c.read(myProfileProvider),
    location: at,
  );

  const me = AuthUser(uid: 'u1');
  const profile = Profile(uid: 'u1', displayName: 'Me', username: 'me');

  test('signed in but profile not loaded yet stays on the splash (slow cold start)', () async {
    expect(route(), isNull, reason: 'auth still restoring');
    auth.ctl.add(me);
    await settle();
    expect(
      route(),
      isNull,
      reason: 'must not jump to profile setup while the profile loads',
    );

    profiles.ctl.add(profile);
    await settle();
    expect(route(), Routes.conversations);
  });

  test('a profile that really is missing still goes to setup', () async {
    auth.ctl.add(me);
    await settle();
    profiles.ctl.add(null);
    await settle();
    expect(route(), Routes.setupProfile);
  });

  test('signing out and back in without a profile reaches setup, not a stuck splash', () async {
    auth.ctl.add(me);
    await settle();
    profiles.ctl.add(null);
    await settle();
    expect(route(), Routes.setupProfile);

    auth.ctl.add(null);
    await settle();
    expect(route(), Routes.signIn);

    auth.ctl.add(me);
    await settle();
    profiles.ctl.add(null);
    await settle();
    expect(route(), Routes.setupProfile);
  });

  test('another account signing in waits for its own profile', () async {
    auth.ctl.add(me);
    await settle();
    profiles.ctl.add(profile);
    await settle();
    expect(route(), Routes.conversations);

    auth.ctl.add(null);
    await settle();
    auth.ctl.add(const AuthUser(uid: 'u2'));
    await settle();
    expect(
      route(),
      isNull,
      reason: "must not reuse u1's profile while u2's loads",
    );
  });

  test('signed out goes to sign-in', () async {
    auth.ctl.add(null);
    await settle();
    expect(route(), Routes.signIn);
  });
}
