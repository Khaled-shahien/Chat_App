import 'dart:io';
import 'dart:typed_data';

import 'package:chat/features/media/data/media_disk_cache.dart';
import 'package:chat/features/media/domain/media_repository.dart';
import 'package:chat/features/media/presentation/media_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeMedia implements MediaRepository {
  int urls = 0;

  @override
  Future<SignedUrl> downloadUrl(String path) async {
    urls++;
    return SignedUrl(
      url: 'https://example.invalid/$path',
      expiresAt: DateTime.now().add(const Duration(hours: 1)),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('media_cache_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  MediaDiskCache cache({int maxBytes = 1000}) =>
      MediaDiskCache(root: () async => tmp, maxBytes: maxBytes);

  test('file names are flat and safe', () {
    expect(MediaDiskCache.fileNameFor('g_1/abc-1.jpg'), 'g_1_abc-1.jpg');
    expect(
      MediaDiskCache.fileNameFor('../../etc/passwd'),
      isNot(contains('/')),
    );
    expect(
      MediaDiskCache.fileNameFor('../../etc/passwd'),
      isNot(contains('..')),
    );
  });

  test('writes, reads back, and misses unknown paths', () async {
    final c = cache();
    await c.write('c/a.jpg', Uint8List.fromList([1, 2, 3]));
    expect(await c.read('c/a.jpg'), [1, 2, 3]);
    expect(await c.read('c/b.jpg'), isNull);
  });

  test('prunes the least recently seen files past the size limit', () async {
    final c = cache(maxBytes: 250);
    await c.write('c/old.jpg', Uint8List(100));
    await File('${tmp.path}/media/c_old.jpg').setLastModified(DateTime(2020));
    await c.write('c/mid.jpg', Uint8List(100));
    await c.write('c/new.jpg', Uint8List(100));
    expect(await c.read('c/old.jpg'), isNull);
    expect(await c.read('c/new.jpg'), isNotNull);
  });

  test('clear removes everything (sign-out)', () async {
    final c = cache();
    await c.write('c/a.jpg', Uint8List(10));
    await c.clear();
    expect(await c.read('c/a.jpg'), isNull);
  });

  test(
    'a second app start reads from disk: no signed URL, no download',
    () async {
      var downloads = 0;
      ProviderContainer start(FakeMedia media) => ProviderContainer(
        overrides: [
          mediaRepositoryProvider.overrideWithValue(media),
          mediaDiskCacheProvider.overrideWithValue(cache()),
          mediaFetcherProvider.overrideWithValue((url) async {
            downloads++;
            return Uint8List.fromList([7, 7]);
          }),
        ],
      );
      final first = FakeMedia();
      final c1 = start(first);
      expect(await c1.read(mediaBytesProvider('c/p.jpg').future), [7, 7]);
      c1.dispose();
      final second = FakeMedia();
      final c2 = start(second);
      expect(await c2.read(mediaBytesProvider('c/p.jpg').future), [7, 7]);
      c2.dispose();
      expect((first.urls, second.urls, downloads), (1, 0, 1));
    },
  );
}
