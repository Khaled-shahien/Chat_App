import 'dart:typed_data';

/// Microphone recording behind an interface, so widgets can be tested without a device.
abstract interface class VoiceRecorder {
  /// Asks the OS for microphone access when needed; false when the user refused.
  Future<bool> hasPermission();

  Future<void> start();

  /// Input level in dBFS (about -60 silence … 0 loudest), sampled while recording.
  Stream<double> levels();

  /// Stops and returns the encoded file (AAC in an MP4 container), or null when empty.
  Future<Uint8List?> stop();

  /// Stops and throws the recording away.
  Future<void> cancel();

  Future<void> dispose();
}

/// What the player reports, merged into one value.
class PlayerSnapshot {
  const PlayerSnapshot({
    this.playing = false,
    this.loading = false,
    this.completed = false,
    this.position = Duration.zero,
    this.duration,
  });

  final bool playing;
  final bool loading;
  final bool completed;
  final Duration position;
  final Duration? duration;
}

/// Playback of one audio URL at a time.
abstract interface class VoicePlayer {
  Stream<PlayerSnapshot> get snapshots;

  /// Loads [url] and returns its duration when the source reports one.
  Future<Duration?> load(String url);

  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> setSpeed(double speed);
  Future<void> dispose();
}
