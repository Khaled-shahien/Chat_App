import 'package:firebase_core/firebase_core.dart';

import 'failure.dart';

/// App-wide Riverpod retry policy (set on the root `ProviderScope`).
///
/// Riverpod 3 retries a failed provider up to 10 times over ~40 s and reports it as loading
/// meanwhile, so error screens ("no longer a member", "link not valid", "could not load")
/// hid behind spinners. Only connection problems are worth retrying, briefly; everything
/// else (permission, not found, deleted, bad input) fails at once and the screen offers its
/// own Try again where that makes sense.
Duration? appRetry(int retryCount, Object error) {
  if (retryCount >= maxRetries) return null;
  if (error case FirebaseException(code: 'deadline-exceeded')) {
    return const Duration(milliseconds: 300) * (1 << retryCount);
  }
  final transient = switch (AppFailure.from(error)) {
    NetworkFailure() => true,
    AuthFailure(kind: AuthFailureKind.network) => true,
    _ => false,
  };
  return transient
      ? const Duration(milliseconds: 300) * (1 << retryCount)
      : null;
}

const maxRetries = 3;
