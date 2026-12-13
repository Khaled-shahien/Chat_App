import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/device_voice.dart';
import '../domain/voice.dart';
import 'media_providers.dart';

final voiceRecorderFactoryProvider = Provider<VoiceRecorder Function()>(
  (ref) => DeviceVoiceRecorder.new,
);

final voicePlayerFactoryProvider = Provider<VoicePlayer Function()>(
  (ref) => JustAudioVoicePlayer.new,
);

/// The one voice note that is loaded, and where it is.
class VoicePlaybackState {
  const VoicePlaybackState({
    this.storagePath,
    this.playing = false,
    this.loading = false,
    this.position = Duration.zero,
    this.duration,
    this.speed = 1,
    this.error,
  });

  final String? storagePath;
  final bool playing;
  final bool loading;
  final Duration position;
  final Duration? duration;
  final double speed;
  final Object? error;

  bool isCurrent(String path) => storagePath == path;

  /// Played share in [0, 1].
  double get progress {
    final total = duration?.inMilliseconds ?? 0;
    if (total <= 0) return 0;
    return (position.inMilliseconds / total).clamp(0.0, 1.0);
  }

  VoicePlaybackState copyWith({
    bool? playing,
    bool? loading,
    Duration? position,
    Duration? duration,
    double? speed,
    Object? error,
  }) => VoicePlaybackState(
    storagePath: storagePath,
    playing: playing ?? this.playing,
    loading: loading ?? this.loading,
    position: position ?? this.position,
    duration: duration ?? this.duration,
    speed: speed ?? this.speed,
    error: error,
  );
}

/// Plays one voice note at a time; starting another stops the current one. Disposed (and
/// silenced) when no bubble on screen is watching, e.g. after leaving the chat.
class VoicePlayback extends Notifier<VoicePlaybackState> {
  static const speeds = [1.0, 1.5, 2.0];

  VoicePlayer? _player;
  StreamSubscription<PlayerSnapshot>? _sub;

  @override
  VoicePlaybackState build() {
    ref.onDispose(() {
      unawaited(_sub?.cancel());
      unawaited(_player?.dispose());
      _player = null;
    });
    return const VoicePlaybackState();
  }

  VoicePlayer _ensurePlayer() {
    final existing = _player;
    if (existing != null) return existing;
    final p = ref.read(voicePlayerFactoryProvider)();
    _player = p;
    _sub = p.snapshots.listen(_onSnapshot);
    return p;
  }

  void _onSnapshot(PlayerSnapshot s) {
    if (state.storagePath == null) return;
    if (s.completed) {
      // Finished: rewind so the next tap plays from the start.
      state = state.copyWith(
        playing: false,
        loading: false,
        position: Duration.zero,
      );
      final p = _player;
      if (p != null) {
        unawaited(
          p
              .pause()
              .then((_) => p.seek(Duration.zero))
              .catchError((Object _) {}),
        );
      }
      return;
    }
    state = state.copyWith(
      playing: s.playing,
      loading: s.loading && s.playing,
      position: s.position,
      duration: s.duration,
    );
  }

  /// Play or pause [storagePath]; [knownDuration] fills the bar before the file loads.
  Future<void> toggle(String storagePath, {Duration? knownDuration}) async {
    final player = _ensurePlayer();
    if (state.isCurrent(storagePath) && state.error == null) {
      if (state.playing) {
        await player.pause();
      } else {
        await player.play();
      }
      return;
    }
    if (state.playing) await player.pause();
    state = VoicePlaybackState(
      storagePath: storagePath,
      loading: true,
      duration: knownDuration,
      speed: state.speed,
    );
    try {
      // Asked directly: reading the auto-disposed signedUrlProvider here, with nothing
      // listening, disposed it before it resolved and playback always failed.
      final url =
          (await ref.read(mediaRepositoryProvider).downloadUrl(storagePath))
              .url;
      if (!state.isCurrent(storagePath)) return;
      final d = await player.load(url);
      if (!state.isCurrent(storagePath)) return;
      await player.setSpeed(state.speed);
      state = state.copyWith(
        duration: d ?? knownDuration,
        loading: false,
        playing: true,
      );
      await player.play();
    } catch (e) {
      if (state.isCurrent(storagePath)) {
        state = state.copyWith(loading: false, playing: false, error: e);
      }
    }
  }

  /// Seeks the loaded note to [fraction] of its length.
  Future<void> seekTo(String storagePath, double fraction) async {
    final d = state.duration;
    if (!state.isCurrent(storagePath) || d == null || _player == null) return;
    final to = d * fraction.clamp(0.0, 1.0);
    state = state.copyWith(position: to);
    await _player!.seek(to);
  }

  Future<void> cycleSpeed() async {
    final i = speeds.indexOf(state.speed);
    final next = speeds[(i + 1) % speeds.length];
    state = state.copyWith(speed: next);
    await _player?.setSpeed(next);
  }
}

final voicePlaybackProvider =
    NotifierProvider.autoDispose<VoicePlayback, VoicePlaybackState>(
      VoicePlayback.new,
    );
