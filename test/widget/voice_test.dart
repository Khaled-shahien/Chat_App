import 'dart:async';
import 'dart:typed_data';

import 'package:chat/features/chat/domain/attachment.dart';
import 'package:chat/features/chat/presentation/outgoing_uploads.dart';
import 'package:chat/features/chat/presentation/voice_record_bar.dart';
import 'package:chat/features/media/domain/media_repository.dart';
import 'package:chat/features/media/domain/voice.dart';
import 'package:chat/features/media/presentation/media_providers.dart';
import 'package:chat/features/media/presentation/voice_message.dart';
import 'package:chat/features/media/presentation/voice_playback.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeRecorder implements VoiceRecorder {
  FakeRecorder({this.allowed = true});

  final bool allowed;
  final log = <String>[];
  final levelsCtl = StreamController<double>.broadcast();

  @override
  Future<bool> hasPermission() async => allowed;

  @override
  Future<void> start() async => log.add('start');

  @override
  Stream<double> levels() => levelsCtl.stream;

  @override
  Future<Uint8List?> stop() async {
    log.add('stop');
    return Uint8List(500);
  }

  @override
  Future<void> cancel() async => log.add('cancel');

  @override
  Future<void> dispose() async => log.add('dispose');
}

class FakePlayer implements VoicePlayer {
  final log = <String>[];
  final ctl = StreamController<PlayerSnapshot>.broadcast();

  @override
  Stream<PlayerSnapshot> get snapshots => ctl.stream;

  @override
  Future<Duration?> load(String url) async {
    log.add('load:$url');
    return const Duration(seconds: 4);
  }

  @override
  Future<void> play() async {
    log.add('play');
    ctl.add(
      const PlayerSnapshot(playing: true, duration: Duration(seconds: 4)),
    );
  }

  @override
  Future<void> pause() async {
    log.add('pause');
    ctl.add(const PlayerSnapshot(duration: Duration(seconds: 4)));
  }

  @override
  Future<void> seek(Duration position) async =>
      log.add('seek:${position.inMilliseconds}');

  @override
  Future<void> setSpeed(double speed) async => log.add('speed:$speed');

  @override
  Future<void> dispose() async => log.add('dispose');
}

/// Real signed-URL path, so a provider lifecycle mistake cannot hide behind an override.
class FakeMedia implements MediaRepository {
  int failures = 0;
  final asked = <String>[];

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
    asked.add(storagePath);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    if (failures > 0) {
      failures--;
      throw Exception('offline');
    }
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
  group('MediaPolicy voice helpers', () {
    test('clock formats minutes and hours', () {
      expect(MediaPolicy.clock(const Duration(seconds: 5)), '0:05');
      expect(
        MediaPolicy.clock(const Duration(minutes: 12, seconds: 30)),
        '12:30',
      );
      expect(
        MediaPolicy.clock(const Duration(hours: 1, minutes: 2, seconds: 3)),
        '1:02:03',
      );
    });

    test('preview names the length', () {
      expect(MediaPolicy.voicePreview(65000), '🎤 Voice message (1:05)');
      expect(MediaPolicy.voicePreview(null), '🎤 Voice message');
    });

    test(
      'waveform resamples to the bar count, keeps peaks, clamps to 0–100',
      () {
        final levels = [for (var i = 0; i < 400; i++) -60.0]..[123] = 0;
        final bars = MediaPolicy.waveformFrom(levels);
        expect(bars, hasLength(MediaPolicy.waveformBars));
        expect(
          bars.where((b) => b == 100),
          hasLength(1),
          reason: 'a short loud word is kept',
        );
        expect(
          bars.where((b) => b == 0),
          hasLength(MediaPolicy.waveformBars - 1),
        );
        expect(MediaPolicy.waveformFrom([-120, 10], bars: 2), [0, 100]);
        expect(MediaPolicy.waveformFrom(const []), isEmpty);
        expect(
          MediaPolicy.waveformFrom([
            double.negativeInfinity,
            double.nan,
            double.infinity,
          ], bars: 3),
          [0, 0, 100],
        );
        expect(MediaPolicy.waveformFrom([-30], bars: 3), [
          50,
          50,
          50,
        ], reason: 'fewer samples than bars');
      },
    );

    test('voice attachment round-trips duration and waveform', () {
      const a = Attachment(
        storagePath: 'c/m/voice.m4a',
        mime: 'audio/mp4',
        size: 9,
        durationMs: 4200,
        waveform: [1, 50, 100],
      );
      final back = Attachment.fromMap(Map<String, dynamic>.from(a.toMap()));
      expect(
        (back.isAudio, back.isImage, back.durationMs),
        (true, false, 4200),
      );
      expect(back.waveform, [1, 50, 100]);
      expect(
        Attachment.fromMap({
          'waveform': [500, -3, 'x'],
        }).waveform,
        [100, 0],
      );
    });
  });

  group('VoiceRecordBar', () {
    Future<({List<PickedVoice> done, List<String> errors, List<int> cancels})>
    pump(WidgetTester tester, FakeRecorder rec) async {
      final done = <PickedVoice>[], errors = <String>[], cancels = <int>[];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            voiceRecorderFactoryProvider.overrideWithValue(() => rec),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: VoiceRecordBar(
                onDone: done.add,
                onError: errors.add,
                onCancel: () => cancels.add(1),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      return (done: done, errors: errors, cancels: cancels);
    }

    testWidgets(
      'without microphone permission it reports and does not record',
      (tester) async {
        final rec = FakeRecorder(allowed: false);
        final r = await pump(tester, rec);
        expect(r.errors, ['Allow microphone access to record voice messages.']);
        expect(rec.log, isNot(contains('start')));
      },
    );

    testWidgets('records, then sends bytes with duration and waveform', (
      tester,
    ) async {
      final rec = FakeRecorder();
      final r = await pump(tester, rec);
      expect(rec.log, ['start']);
      rec.levelsCtl
        ..add(-60)
        ..add(0);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1100)),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('0:01'), findsOneWidget);

      await tester.tap(find.byKey(const Key('voiceSend')));
      await tester.pump();
      expect(rec.log, ['start', 'stop']);
      final v = r.done.single;
      expect(v.bytes, hasLength(500));
      expect(v.duration, greaterThanOrEqualTo(const Duration(seconds: 1)));
      expect(v.waveform, hasLength(MediaPolicy.waveformBars));
      expect(v.waveform, contains(100));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('an accidental tap (under 1 s) is not sent', (tester) async {
      final rec = FakeRecorder();
      final r = await pump(tester, rec);
      await tester.tap(find.byKey(const Key('voiceSend')));
      await tester.pump();
      expect(r.done, isEmpty);
      expect(r.errors, ['Recording too short.']);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('discard cancels the recording', (tester) async {
      final rec = FakeRecorder();
      final r = await pump(tester, rec);
      await tester.tap(find.byKey(const Key('voiceCancel')));
      await tester.pump();
      expect(rec.log, ['start', 'cancel']);
      expect((r.cancels.length, r.done.length), (1, 0));
      await tester.pumpWidget(const SizedBox());
      expect(rec.log.last, 'dispose');
    });

    testWidgets(
      'voice note: a failed link shows "Could not play" and retry asks again',
      (tester) async {
        final player = FakePlayer();
        final media = FakeMedia()..failures = 1;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              voicePlayerFactoryProvider.overrideWithValue(() => player),
              mediaRepositoryProvider.overrideWithValue(media),
            ],
            child: const MaterialApp(
              home: Scaffold(
                body: VoiceNoteBody(
                  attachment: Attachment(
                    storagePath: 'c1/m1/voice.m4a',
                    mime: 'audio/mp4',
                    size: 9,
                    durationMs: 4000,
                  ),
                  color: Colors.black,
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.byKey(const Key('voicePlay_c1/m1/voice.m4a')));
        await tester.pumpAndSettle();
        expect(find.text('Could not play'), findsOneWidget);
        expect(player.log, isNot(contains('play')));

        await tester.tap(find.byTooltip('Retry'));
        await tester.pumpAndSettle();
        expect(media.asked, hasLength(2));
        expect(player.log.last, 'play');
        expect(find.text('Could not play'), findsNothing);
      },
    );
  });

  group('VoiceNoteBody', () {
    const a = Attachment(
      storagePath: 'c1/m1/voice.m4a',
      mime: 'audio/mp4',
      size: 9,
      durationMs: 4000,
      waveform: [10, 20, 30],
    );
    const b = Attachment(
      storagePath: 'c1/m2/voice.m4a',
      mime: 'audio/mp4',
      size: 9,
      durationMs: 7000,
    );

    testWidgets(
      'shows length, plays via a signed URL, pauses, changes speed, one at a time',
      (tester) async {
        final player = FakePlayer();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              voicePlayerFactoryProvider.overrideWithValue(() => player),
              mediaRepositoryProvider.overrideWithValue(FakeMedia()),
            ],
            child: const MaterialApp(
              home: Scaffold(
                body: Column(
                  children: [
                    VoiceNoteBody(attachment: a, color: Colors.black),
                    VoiceNoteBody(attachment: b, color: Colors.black),
                  ],
                ),
              ),
            ),
          ),
        );
        expect(find.text('0:04'), findsOneWidget);
        expect(find.text('0:07'), findsOneWidget);
        expect(find.byKey(const Key('voiceSpeed')), findsNothing);

        await tester.tap(find.byKey(const Key('voicePlay_c1/m1/voice.m4a')));
        await tester.pumpAndSettle();
        expect(player.log, [
          'load:https://signed/c1/m1/voice.m4a',
          'speed:1.0',
          'play',
        ]);
        expect(find.byTooltip('Pause'), findsOneWidget);

        await tester.tap(find.byKey(const Key('voiceSpeed')));
        await tester.pump();
        expect(player.log.last, 'speed:1.5');
        expect(find.text('1.5×'), findsOneWidget);

        await tester.tap(find.byKey(const Key('voicePlay_c1/m1/voice.m4a')));
        await tester.pumpAndSettle();
        expect(player.log.last, 'pause');

        // Starting the second note replaces the first, keeping the chosen speed.
        await tester.tap(find.byKey(const Key('voicePlay_c1/m2/voice.m4a')));
        await tester.pumpAndSettle();
        expect(player.log.sublist(player.log.length - 3), [
          'load:https://signed/c1/m2/voice.m4a',
          'speed:1.5',
          'play',
        ]);
        expect(
          find.byTooltip('Pause'),
          findsOneWidget,
          reason: 'only the second shows as playing',
        );

        // Leaving the screen releases the player, so audio stops.
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        expect(player.log.last, 'dispose');
      },
    );
  });
}
