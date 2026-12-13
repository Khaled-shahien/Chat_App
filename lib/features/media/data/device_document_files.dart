import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/document_files.dart';

/// Keeps downloaded documents in the app's cache folder (the OS may clear it), one folder
/// per storage path so two files with the same name never collide.
class DeviceDocumentFiles implements DocumentFiles {
  DeviceDocumentFiles({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  Future<File> _fileFor(String storagePath, String name) async {
    // `conversationId/messageId/file`: the ids are unique and path-safe.
    final cut = storagePath.lastIndexOf('/');
    final key = (cut > 0 ? storagePath.substring(0, cut) : storagePath)
        .replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    // The name is only for the receiving app's title bar; strip anything path-like.
    var safe = name.replaceAll(RegExp(r'[/\\:*?"<>|\x00-\x1f]'), '_').trim();
    if (safe.isEmpty || RegExp(r'^\.+$').hasMatch(safe)) safe = 'file';
    // The OS cache folder: private to the app, and the OS may clear it when space runs low.
    final cache = await getTemporaryDirectory();
    return File('${cache.path}/docs/$key/$safe');
  }

  @override
  Future<String?> cached(String storagePath, String name) async {
    final f = await _fileFor(storagePath, name);
    return await f.exists() && await f.length() > 0 ? f.path : null;
  }

  @override
  Future<String> download(
    String url,
    String storagePath,
    String name, {
    void Function(double progress)? onProgress,
  }) async {
    final target = await _fileFor(storagePath, name);
    await target.parent.create(recursive: true);
    final part = File('${target.path}.part');
    final res = await _client.send(http.Request('GET', Uri.parse(url)));
    if (res.statusCode != 200) {
      throw HttpException('download ${res.statusCode}', uri: Uri.parse(url));
    }
    final total = res.contentLength ?? 0;
    final sink = part.openWrite();
    var got = 0;
    try {
      await for (final chunk in res.stream) {
        sink.add(chunk);
        got += chunk.length;
        if (total > 0) onProgress?.call(got / total);
      }
    } finally {
      await sink.close();
    }
    // Rename only when complete, so a half download is never opened as the file.
    await part.rename(target.path);
    return target.path;
  }

  @override
  Future<OpenOutcome> open(String path, String mime) async {
    final r = await OpenFilex.open(path, type: mime);
    return switch (r.type) {
      ResultType.done => OpenOutcome.opened,
      ResultType.noAppToOpen => OpenOutcome.noApp,
      _ => OpenOutcome.failed,
    };
  }
}
