/// Signed-in identity, independent of Firebase types.
class AuthUser {
  const AuthUser({required this.uid, this.email});

  final String uid;
  final String? email;
}

abstract interface class AuthRepository {
  Stream<AuthUser?> authStateChanges();
  AuthUser? get currentUser;
  Future<void> signIn({required String email, required String password});

  /// Creates the account and its private `users/{uid}` document.
  Future<void> signUp({required String email, required String password});
  Future<void> sendPasswordReset(String email);
  Future<void> signOut();

  /// Fresh Firebase ID token for calling the Supabase Edge Functions.
  Future<String> idToken();
}
