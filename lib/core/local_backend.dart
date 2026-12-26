import 'package:flutter/foundation.dart';

/// The backend on this computer (`tests/local`): Firebase emulators and the Edge Functions.
///
/// Set with `--dart-define=LOCAL_BACKEND=10.0.2.2`, the computer's address as an Android
/// emulator sees it. A release build ignores it.
abstract final class LocalBackend {
  static const host = String.fromEnvironment('LOCAL_BACKEND');
  static const enabled = !kReleaseMode && host != '';

  static const authPort = 9099;
  static const firestorePort = 8080;
  static const databasePort = 9000;
  static const functionsUrl = 'http://$host:54321/functions/v1';
}
