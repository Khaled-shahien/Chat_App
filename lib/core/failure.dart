import 'package:firebase_auth/firebase_auth.dart';

/// User-facing failure categories. `AppTexts.failure` says them in the language on screen.
sealed class AppFailure implements Exception {
  const AppFailure(this.message);

  /// Developer-facing detail; never shown verbatim to users.
  final String message;

  /// Maps Firebase and network errors into [AppFailure]s.
  static AppFailure from(Object error) => switch (error) {
    AppFailure() => error,
    FirebaseAuthException(:final code) => AuthFailure.fromCode(code),
    FirebaseException(code: 'permission-denied') => const PermissionFailure(
      'permission-denied',
    ),
    FirebaseException(code: 'unavailable') => const NetworkFailure(
      'unavailable',
    ),
    _ => UnknownFailure(error.toString()),
  };
}

final class AuthFailure extends AppFailure {
  const AuthFailure(super.message, this.kind);

  final AuthFailureKind kind;

  factory AuthFailure.fromCode(String code) => AuthFailure(code, switch (code) {
    'invalid-email' => AuthFailureKind.invalidEmail,
    'user-not-found' ||
    'wrong-password' ||
    'invalid-credential' => AuthFailureKind.wrongCredentials,
    'email-already-in-use' => AuthFailureKind.emailInUse,
    'weak-password' => AuthFailureKind.weakPassword,
    'too-many-requests' => AuthFailureKind.tooManyRequests,
    'network-request-failed' => AuthFailureKind.network,
    _ => AuthFailureKind.unknown,
  });
}

enum AuthFailureKind {
  invalidEmail,
  wrongCredentials,
  emailInUse,
  weakPassword,
  tooManyRequests,
  network,
  unknown,
}

final class UsernameTakenFailure extends AppFailure {
  const UsernameTakenFailure() : super('username-taken');
}

final class PermissionFailure extends AppFailure {
  const PermissionFailure(super.message);
}

final class NetworkFailure extends AppFailure {
  const NetworkFailure(super.message);
}

enum MediaFailureKind {
  tooLarge,
  unsupportedType,
  rateLimited,
  notFound,
  uploadFailed,
}

/// Errors from the `media-url` Edge Function or the signed upload itself.
final class MediaFailure extends AppFailure {
  const MediaFailure(super.message, this.kind);

  final MediaFailureKind kind;

  factory MediaFailure.fromStatus(int status) =>
      MediaFailure('http $status', switch (status) {
        413 => MediaFailureKind.tooLarge,
        415 => MediaFailureKind.unsupportedType,
        429 => MediaFailureKind.rateLimited,
        404 => MediaFailureKind.notFound,
        _ => MediaFailureKind.uploadFailed,
      });
}

/// An invite link that is not valid (any more): unknown, reset or turned off.
final class InviteNotFoundFailure extends AppFailure {
  const InviteNotFoundFailure() : super('invite-not-found');
}

final class UnknownFailure extends AppFailure {
  const UnknownFailure(super.message);
}
