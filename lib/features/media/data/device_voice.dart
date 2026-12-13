import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:just_audio/just_audio.dart';
import 'package:record/record.dart';

import '../domain/voice.dart';

/// Records AAC-LC mono into a temp file that is read back and deleted on stop.
class DeviceVoiceRecorder implements VoiceRecorder {
  final _recorder = AudioRecorder();
  String? _path;

  @override
  Future<bool> hasPermission() => _recorder.hasPermission();

  @override
  Future<void> start() async {
    final path =
        '${Directory.systemTemp.path}/voice_${DateTime.now().microsecondsSinceEpoch}.m4a';
    _path = path;
    // 48 kbps mono keeps a minute of speech near 360 KB on the free storage tier.
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 48000,
        sampleRate: 44100,
        numChannels: 1,
        noiseSuppress: true,
        echoCancel: true,
      ),
      path: path,
    );
  }

  @override
  // Polled directly: the plugin's onAmplitudeChanged stream stayed silent on Android
  // (it gates on isRecording()), which left voice notes without a waveform.
  Stream<double> levels() =>
      Stream<void>.periodic(const Duration(milliseconds: 100))
          .asyncMap((_) => _recorder.getAmplitude())
          .map((a) => a.current);

  @override
  Future<Uint8List?> stop() async {
    final path = await _recorder.stop() ?? _path;
    _path = null;
    if (path == null) return null;
    final file = File(path);
    if (!await file.exists()) return null;
    try {
      final bytes = await file.readAsBytes();
      return bytes.isEmpty ? null : bytes;
    } finally {
      unawaited(file.delete().then((_) {}, onError: (Object _) {}));
    }
  }

  @override
  Future<void> cancel() async {
    final path = _path;
    _path = null;
    await _recorder.cancel();
    if (path != null) {
      unawaited(File(path).delete().then((_) {}, onError: (Object _) {}));
    }
  }

  @override
  Future<void> dispose() => _recorder.dispose();
}

class JustAudioVoicePlayer implements VoicePlayer {
  final _player = AudioPlayer();

  @override
  Stream<PlayerSnapshot> get snapshots {
    late StreamController<PlayerSnapshot> controller;
    final subs = <StreamSubscription<Object?>>[];
    void emit() {
      final s = _player.playerState;
      controller.add(
        PlayerSnapshot(
          playing: s.playing && s.processingState != ProcessingState.completed,
          loading:
              s.processingState == ProcessingState.loading ||
              s.processingState == ProcessingState.buffering,
          completed: s.processingState == ProcessingState.completed,
          position: _player.position,
          duration: _player.duration,
        ),
      );
    }

    controller = StreamController<PlayerSnapshot>(
      onListen: () {
        subs
          ..add(_player.playerStateStream.listen((_) => emit()))
          ..add(_player.positionStream.listen((_) => emit()))
          ..add(_player.durationStream.listen((_) => emit()));
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
      },
    );
    return controller.stream;
  }

  @override
  Future<Duration?> load(String url) => _player.setUrl(url);

  @override
  Future<void> play() async {
    // just_audio's play() completes when playback stops, not when it starts.
    unawaited(_player.play());
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Future<void> dispose() => _player.dispose();
}
