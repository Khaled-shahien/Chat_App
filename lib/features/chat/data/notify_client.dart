import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/backend_config.dart';

/// Asks the trusted `notify` Edge Function to push a committed message to recipients.
/// Best effort: failures are swallowed; the message itself is already delivered via sync.
class NotifyClient {
  NotifyClient({
    required Future<String> Function() idToken,
    http.Client? client,
  }) : _idToken = idToken, // ignore: prefer_initializing_formals
       _client = client ?? http.Client();

  final Future<String> Function() _idToken;
  final http.Client _client;

  Future<bool> notify({
    required String conversationId,
    required String messageId,
  }) async {
    try {
      final res = await _client
          .post(
            Uri.parse('${BackendConfig.supabaseFunctionsUrl}/notify'),
            headers: {
              'authorization': 'Bearer ${await _idToken()}',
              'content-type': 'application/json',
            },
            body: jsonEncode({
              'conversationId': conversationId,
              'messageId': messageId,
            }),
          )
          .timeout(const Duration(seconds: 15));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
