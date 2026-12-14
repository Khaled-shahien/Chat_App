import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Chat images kept in the app's private cache folder, keyed by storage path. Paths are never
/// reused (each upload gets a new name), so a cached file never goes stale.
///
/// Profile and group photos are not cached here: their access ends with a block, and a copy on
/// disk would outlive that.
class MediaDiskCache {
  MediaDiskCache({
    Future<Directory> Function()? root,
    this.maxBytes = 200 * 1024 * 1024,
  }) : _root = root ?? getApplicationCacheDirectory;

  final Future<Directory> Function() _root;
  final int maxBytes;
  Directory? _dir;

  /// File name for a storage path: only safe characters, nothing that climbs folders.
  static String fileNameFor(String storagePath) => storagePath
      .replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_')
      .replaceAll('..', '_');

  Future<Directory> _folder() async {
    final dir = _dir ??= Directory('${(await _root()).path}/media');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<Uint8List?> read(String storagePath) async {
    final file = File('${(await _folder()).path}/${fileNameFor(storagePath)}');
    if (!await file.exists()) return null;
    // Touch it, so pruning drops the least recently seen first.
    await file.setLastModified(DateTime.now()).catchError((Object _) {});
    return file.readAsBytes();
  }

  Future<void> write(String storagePath, Uint8List bytes) async {
    final dir = await _folder();
    final file = File('${dir.path}/${fileNameFor(storagePath)}');
    final tmp = File('${file.path}.part');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(file.path);
    await prune();
  }

  /// Deletes the oldest files until the folder fits in [maxBytes].
  Future<void> prune() async {
    final dir = await _folder();
    final files = [
      for (final e in dir.listSync())
        if (e is File && !e.path.endsWith('.part')) e,
    ];
    var total = files.fold<int>(0, (sum, f) => sum + f.lengthSync());
    if (total <= maxBytes) return;
    files.sort((a, b) => a.lastModifiedSync().compareTo(b.lastModifiedSync()));
    for (final f in files) {
      if (total <= maxBytes) break;
      total -= f.lengthSync();
      await f.delete().catchError((Object _) => f);
    }
  }

  /// On sign-out: the next account on this device must not see these images.
  Future<void> clear() async {
    final dir = await _folder();
    if (await dir.exists()) await dir.delete(recursive: true);
    _dir = null;
  }
}
