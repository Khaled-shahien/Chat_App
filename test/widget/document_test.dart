import 'dart:typed_data';

import 'package:chat/features/chat/domain/attachment.dart';
import 'package:chat/features/media/domain/document_files.dart';
import 'package:chat/features/media/domain/media_repository.dart';
import 'package:chat/features/media/presentation/document_message.dart';
import 'package:chat/features/media/presentation/media_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/texts.dart';

class FakeFiles implements DocumentFiles {
  final log = <String>[];
  final local = <String, String>{};
  OpenOutcome outcome = OpenOutcome.opened;

  @override
  Future<String?> cached(String storagePath, String name) async =>
      local[storagePath];

  @override
  Future<String> download(
    String url,
    String storagePath,
    String name, {
    void Function(double progress)? onProgress,
  }) async {
    log.add('download:$url');
    onProgress?.call(0.5);
    onProgress?.call(1);
    return local[storagePath] = '/cache/$name';
  }

  @override
  Future<OpenOutcome> open(String path, String mime) async {
    log.add('open:$path:$mime');
    return outcome;
  }
}

class FakeMedia implements MediaRepository {
  bool fail = false;

  @override
  Future<void> delete(String storagePath) async => deleted.add(storagePath);

  @override
  Future<List<String>> forwardFiles({
    required String fromConversationId,
    required String fromMessageId,
    required String toConversationId,
    required String toMessageId,
  }) => throw UnimplementedError();

  final deleted = <String>[];

  @override
  Future<SignedUrl> downloadUrl(String storagePath) async {
    if (fail) throw Exception('offline');
    return SignedUrl(
      url: 'https://signed/$storagePath',
      expiresAt: DateTime.now().add(const Duration(hours: 1)),
    );
  }

  @override
  Future<UploadTicket> requestUpload({
    required String conversationId,
    required String messageId,
    required String fileName,
    required String contentType,
    required int size,
  }) => throw UnimplementedError();

  @override
  Future<void> upload(
    UploadTicket ticket,
    Uint8List bytes, {
    required String contentType,
    void Function(double progress)? onProgress,
  }) => throw UnimplementedError();
}

void main() {
  group('MediaPolicy documents', () {
    test('accepts the bucket allow-list by extension, case-insensitive', () {
      expect(MediaPolicy.documentMimeFor('Report.PDF'), 'application/pdf');
      expect(
        MediaPolicy.documentMimeFor('a.docx'),
        contains('wordprocessingml'),
      );
      expect(MediaPolicy.documentMimeFor('a.xlsx'), contains('spreadsheetml'));
      expect(MediaPolicy.documentMimeFor('a.pptx'), contains('presentationml'));
      expect(MediaPolicy.documentMimeFor('notes.txt'), 'text/plain');
      expect(MediaPolicy.documentMimeFor('a.zip'), 'application/zip');
      for (final bad in [
        'run.exe',
        'app.apk',
        'x.html',
        'noext',
        'trailing.',
        'a.pdf.exe',
      ]) {
        expect(MediaPolicy.documentMimeFor(bad), isNull, reason: bad);
      }
    });

    test('display name is one line and keeps the extension when shortened', () {
      expect(MediaPolicy.documentName('  a\nb.pdf '), 'a b.pdf');
      final long = '${'x' * 300}.pdf';
      final shown = MediaPolicy.documentName(long);
      expect(shown.length, MediaPolicy.maxDocumentNameLength);
      expect(shown, endsWith('….pdf'));
      expect(MediaPolicy.documentName('   '), 'file');
    });

    test('sizes and labels', () {
      expect(MediaPolicy.humanSize(512), '512 B');
      expect(MediaPolicy.humanSize(1536), '1.5 KB');
      expect(MediaPolicy.humanSize(12 * 1024 * 1024), '12 MB');
      expect(en.documentType('x.docx'), 'DOCX');
      expect(en.documentType(null), 'FILE');
      expect(MediaPolicy.documentPreview('Q3.pdf'), '📄 Q3.pdf');
    });
  });

  group('DocumentBody', () {
    const doc = Attachment(
      storagePath: 'c1/m1/Q3_report.pdf',
      mime: 'application/pdf',
      size: 1536,
      name: 'Q3 report.pdf',
    );

    Future<(FakeFiles, FakeMedia)> pump(WidgetTester tester) async {
      final files = FakeFiles();
      final media = FakeMedia();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            documentFilesProvider.overrideWithValue(files),
            mediaRepositoryProvider.overrideWithValue(media),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: Center(
                child: DocumentBody(attachment: doc, color: Colors.black),
              ),
            ),
          ),
        ),
      );
      return (files, media);
    }

    testWidgets('shows name, type and size', (tester) async {
      await pump(tester);
      expect(find.text('Q3 report.pdf'), findsOneWidget);
      expect(find.text('PDF · 1.5 KB'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Document Q3 report.pdf, 1.5 KB'),
        findsOneWidget,
      );
    });

    testWidgets(
      'first tap downloads via a signed URL then opens; second tap reuses the copy',
      (tester) async {
        final (files, _) = await pump(tester);
        await tester.tap(find.text('Q3 report.pdf'));
        await tester.pumpAndSettle();
        expect(files.log, [
          'download:https://signed/c1/m1/Q3_report.pdf',
          'open:/cache/Q3 report.pdf:application/pdf',
        ]);

        await tester.tap(find.text('Q3 report.pdf'));
        await tester.pumpAndSettle();
        expect(files.log.where((l) => l.startsWith('download')), hasLength(1));
        expect(files.log.last, startsWith('open:'));
        expect(find.byType(SnackBar), findsNothing);
      },
    );

    testWidgets('no app to open it says so', (tester) async {
      final (files, _) = await pump(tester);
      files.outcome = OpenOutcome.noApp;
      await tester.tap(find.text('Q3 report.pdf'));
      await tester.pumpAndSettle();
      expect(
        find.text('No app on this device can open PDF files.'),
        findsOneWidget,
      );
    });

    testWidgets('a failed download says so and nothing is opened', (
      tester,
    ) async {
      final (files, media) = await pump(tester);
      media.fail = true;
      await tester.tap(find.text('Q3 report.pdf'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Could not download the file.'),
        findsOneWidget,
      );
      expect(files.log, isEmpty);
    });
  });
}
