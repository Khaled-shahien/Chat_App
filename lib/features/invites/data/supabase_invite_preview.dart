import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/backend_config.dart';
import '../../../core/failure.dart';
import '../domain/invite.dart';

/// Calls the `invite-preview` Edge Function with my Firebase ID token.
class SupabaseInvitePreview implements InvitePreviewSource {
  SupabaseInvitePreview({
    required Future<String> Function() idToken,
    http.Client? client,
  }) : _idToken = idToken, // ignore: prefer_initializing_formals
       _client = client ?? http.Client();

  final Future<String> Function() _idToken;
  final http.Client _client;

  @override
  Future<InvitePreview> preview(String code) async {
    final http.Response res;
    try {
      res = await _client
          .post(
            Uri.parse('${BackendConfig.supabaseFunctionsUrl}/invite-preview'),
            headers: {
              'authorization': 'Bearer ${await _idToken()}',
              'content-type': 'application/json',
            },
            body: jsonEncode({'code': code}),
          )
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const NetworkFailure('invite-preview timeout');
    } on http.ClientException catch (e) {
      throw NetworkFailure(e.message);
    }
    if (res.statusCode == 404 || res.statusCode == 400) {
      throw const InviteNotFoundFailure();
    }
    if (res.statusCode != 200) {
      throw UnknownFailure('invite-preview ${res.statusCode}');
    }
    final r = jsonDecode(res.body) as Map<String, dynamic>;
    return InvitePreview(
      conversationId: r['conversationId'] as String,
      name: r['name'] as String? ?? 'Group',
      memberCount: (r['memberCount'] as num?)?.toInt() ?? 0,
      photoUrl: r['photoUrl'] as String?,
      member: r['member'] == true,
    );
  }
}
