import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/failure.dart';
import '../domain/auth_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth, this._db);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  AuthUser? _map(User? u) =>
      u == null ? null : AuthUser(uid: u.uid, email: u.email);

  @override
  Stream<AuthUser?> authStateChanges() => _auth.authStateChanges().map(_map);

  @override
  AuthUser? get currentUser => _map(_auth.currentUser);

  @override
  Future<void> signIn({required String email, required String password}) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } catch (e) {
      throw AppFailure.from(e);
    }
  }

  @override
  Future<void> signUp({required String email, required String password}) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      // The account exists from here on. Its settings all have defaults, so a lost connection
      // now must not look like a failed sign-up: trying again would say "email already in use".
      unawaited(
        _db
            .doc('users/${cred.user!.uid}')
            .set({
              'createdAt': FieldValue.serverTimestamp(),
              'settings': {
                'notificationPreview': 'full',
                'readReceipts': true,
                'sounds': true,
                'haptics': true,
              },
            })
            .catchError((Object _) {}),
      );
    } catch (e) {
      throw AppFailure.from(e);
    }
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } catch (e) {
      throw AppFailure.from(e);
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<String> idToken() async {
    final token = await _auth.currentUser?.getIdToken();
    if (token == null) throw const PermissionFailure('signed-out');
    return token;
  }
}
