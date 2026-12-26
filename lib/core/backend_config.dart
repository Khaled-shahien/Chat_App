import 'local_backend.dart';

/// Public endpoints of the zero-cost backend (ADR-001). No secrets live here.
abstract final class BackendConfig {
  static const supabaseFunctionsUrl = LocalBackend.enabled
      ? LocalBackend.functionsUrl
      : 'https://rgsqetlqpqfcnjpjiqzm.supabase.co/functions/v1';

  /// Realtime Database (presence and typing). Passed explicitly: adding it to the Dart
  /// FirebaseOptions would no longer match the native config and break startup.
  static const realtimeDatabaseUrl =
      'https://khaledshahien-chat-dev-default-rtdb.europe-west1.firebasedatabase.app';
}
