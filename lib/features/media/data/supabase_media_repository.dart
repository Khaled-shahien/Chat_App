import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../../core/backend_config.dart';
import '../../../core/failure.dart';
import '../domain/media_repository.dart';

/// Talks to the `media-url` Edge Function; bytes go straight to Supabase Storage.
class SupabaseMediaRepository
    implements MediaRepository, GroupPhotoStore, ProfilePhotoStore {
  SupabaseMediaRepository({
    required Future<String> Function() idToken,
    http.Client? client,
  }) : _idToken = idToken, // ignore: prefer_initializing_formals
       _client = client ?? http.Client();

  final Future<String> Function() _idToken;
  final http.Client _client;

  static const _chunk = 64 * 1024;

  Future<Map<String, dynamic>> _call(Map<String, Object> body) async {
    final http.Response res;
    try {
      res = await _client
          .post(
            Uri.parse('${BackendConfig.supabaseFunctionsUrl}/media-url'),
            headers: {
              'authorization': 'Bearer ${await _idToken()}',
              'content-type': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const NetworkFailure('media-url timeout');
    } on http.ClientException catch (e) {
      throw NetworkFailure(e.message);
    }
    if (res.statusCode == 403) throw const PermissionFailure('media-url 403');
    if (res.statusCode != 200) throw MediaFailure.fromStatus(res.statusCode);
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  @override
  Future<UploadTicket> requestUpload({
    required String conversationId,
    required String messageId,
    required String fileName,
    required String contentType,
    required int size,
  }) async {
    final r = await _call({
      'action': 'upload',
      'conversationId': conversationId,
      'messageId': messageId,
      'fileName': fileName,
      'contentType': contentType,
      'size': size,
    });
    return UploadTicket(
      path: r['path'] as String,
      uploadUrl: r['uploadUrl'] as String,
    );
  }

  @override
  Future<void> upload(
    UploadTicket ticket,
    Uint8List bytes, {
    required String contentType,
    void Function(double progress)? onProgress,
  }) async {
    final req = http.StreamedRequest('PUT', Uri.parse(ticket.uploadUrl))
      ..headers['content-type'] = contentType
      ..contentLength = bytes.length;
    final send = _client.send(req);
    var sent = 0;
    for (var i = 0; i < bytes.length; i += _chunk) {
      final end = i + _chunk < bytes.length ? i + _chunk : bytes.length;
      req.sink.add(bytes.sublist(i, end));
      sent = end;
      onProgress?.call(sent / bytes.length);
      // Yield so the progress listener can repaint between chunks.
      await Future<void>.delayed(Duration.zero);
    }
    unawaited(req.sink.close());
    final http.StreamedResponse res;
    try {
      res = await send.timeout(const Duration(minutes: 2));
    } on TimeoutException {
      throw const NetworkFailure('upload timeout');
    } on http.ClientException catch (e) {
      throw NetworkFailure(e.message);
    }
    await res.stream.drain<void>();
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw MediaFailure.fromStatus(res.statusCode);
    }
  }

  @override
  Future<SignedUrl> downloadUrl(String storagePath) async {
    final r = await _call({'action': 'download', 'path': storagePath});
    final ttl = (r['expiresIn'] as num?)?.toInt() ?? 3600;
    return SignedUrl(
      url: r['url'] as String,
      expiresAt: DateTime.now().add(Duration(seconds: ttl)),
    );
  }

  @override
  Future<List<String>> forwardFiles({
    required String fromConversationId,
    required String fromMessageId,
    required String toConversationId,
    required String toMessageId,
  }) async {
    final r = await _call({
      'action': 'forward',
      'from': {
        'conversationId': fromConversationId,
        'messageId': fromMessageId,
      },
      'to': {'conversationId': toConversationId, 'messageId': toMessageId},
    });
    return [for (final p in r['paths'] as List) p as String];
  }

  @override
  Future<void> delete(String storagePath) =>
      _call({'action': 'delete', 'path': storagePath});

  @override
  Future<UploadTicket> requestGroupPhotoUpload({
    required String conversationId,
    required String contentType,
    required int size,
  }) async {
    final r = await _call({
      'action': 'group-photo',
      'conversationId': conversationId,
      'contentType': contentType,
      'size': size,
    });
    return UploadTicket(
      path: r['path'] as String,
      uploadUrl: r['uploadUrl'] as String,
    );
  }

  @override
  Future<void> cleanupGroupPhotos(String conversationId) => _call({
    'action': 'group-photo-cleanup',
    'conversationId': conversationId,
  });

  @override
  Future<UploadTicket> requestProfilePhotoUpload({
    required String contentType,
    required int size,
  }) async {
    final r = await _call({
      'action': 'profile-photo',
      'contentType': contentType,
      'size': size,
    });
    return UploadTicket(
      path: r['path'] as String,
      uploadUrl: r['uploadUrl'] as String,
    );
  }

  @override
  Future<void> cleanupProfilePhotos() =>
      _call({'action': 'profile-photo-cleanup'});
}
