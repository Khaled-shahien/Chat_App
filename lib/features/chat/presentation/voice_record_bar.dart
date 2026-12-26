import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../media/domain/voice.dart';
import '../../media/presentation/voice_message.dart';
import '../../media/presentation/voice_playback.dart';
import '../domain/attachment.dart';
import 'outgoing_uploads.dart';
import '../../../l10n/l10n.dart';

/// Takes the composer's place while recording: discard, timer with live level, send.
/// Recording starts as soon as it is shown and stops on its own at the length limit.
class VoiceRecordBar extends ConsumerStatefulWidget {
  const VoiceRecordBar({
    super.key,
    required this.onDone,
    required this.onCancel,
    required this.onError,
  });

  final ValueChanged<PickedVoice> onDone;
  final VoidCallback onCancel;

  /// Recording could not start or produced nothing usable; the bar should close.
  final ValueChanged<String> onError;

  @override
  ConsumerState<VoiceRecordBar> createState() => _VoiceRecordBarState();
}

class _VoiceRecordBarState extends ConsumerState<VoiceRecordBar> {
  late final VoiceRecorder _recorder = ref.read(voiceRecorderFactoryProvider)();
  final _elapsed = Stopwatch();
  final _levels = <double>[];
  StreamSubscription<double>? _levelSub;
  Timer? _ticker;
  bool _recording = false;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      if (!await _recorder.hasPermission()) {
        if (mounted) {
          widget.onError(context.l10n.allowMicrophone);
        }
        return;
      }
      if (!mounted) return;
      await _recorder.start();
      if (!mounted) {
        await _recorder.cancel();
        return;
      }
      _recording = true;
      _elapsed.start();
      _levelSub = _recorder.levels().listen(
        _levels.add,
        onError: (Object _) {},
      );
      _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) {
        if (_elapsed.elapsed >= MediaPolicy.maxVoiceDuration) {
          unawaited(_send());
        } else {
          setState(() {});
        }
      });
      setState(() {});
    } catch (_) {
      if (mounted) widget.onError(context.l10n.recordingFailed);
    }
  }

  void _stopTimers() {
    _elapsed.stop();
    _ticker?.cancel();
    unawaited(_levelSub?.cancel());
  }

  Future<void> _send() async {
    if (_finishing || !_recording) return;
    setState(() => _finishing = true);
    _stopTimers();
    final duration = _elapsed.elapsed;
    try {
      final bytes = await _recorder.stop();
      _recording = false;
      if (!mounted) return;
      if (bytes == null || duration < MediaPolicy.minVoiceDuration) {
        widget.onError(context.l10n.recordingTooShort);
        return;
      }
      widget.onDone(
        PickedVoice(
          bytes: bytes,
          duration: duration,
          waveform: MediaPolicy.waveformFrom(_levels),
        ),
      );
    } catch (_) {
      if (mounted) widget.onError(context.l10n.recordingNotSaved);
    }
  }

  Future<void> _discard() async {
    if (_finishing) return;
    _finishing = true;
    _stopTimers();
    if (_recording) {
      _recording = false;
      await _recorder.cancel().catchError((Object _) {});
    }
    if (mounted) widget.onCancel();
  }

  @override
  void dispose() {
    _stopTimers();
    if (_recording) unawaited(_recorder.cancel().catchError((Object _) {}));
    unawaited(_recorder.dispose().catchError((Object _) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final recent = _levels.length > MediaPolicy.waveformBars
        ? _levels.sublist(_levels.length - MediaPolicy.waveformBars)
        : _levels;
    // Newest level on the right; empty slots on the left until the bar fills.
    final bars = [
      ...List.filled(MediaPolicy.waveformBars - recent.length, 0),
      ...MediaPolicy.waveformFrom(recent, bars: recent.length),
    ];
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        child: Row(
          children: [
            IconButton(
              key: const Key('voiceCancel'),
              tooltip: context.l10n.discardRecording,
              onPressed: _discard,
              icon: Icon(Icons.delete_outline, color: scheme.error),
            ),
            Expanded(
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.fiber_manual_record,
                      size: 14,
                      color: _recording ? scheme.error : scheme.outline,
                      semanticLabel: _recording ? context.l10n.recording : null,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      MediaPolicy.clock(_elapsed.elapsed),
                      key: const Key('voiceTimer'),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 28,
                        child: CustomPaint(
                          painter: WaveformPainter(
                            bars: bars,
                            progress: 1,
                            played: scheme.primary,
                            unplayed: scheme.outline,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              key: const Key('voiceSend'),
              tooltip: context.l10n.sendVoice,
              onPressed: _recording && !_finishing ? _send : null,
              // Finalising the file can take a moment on some devices.
              icon: _finishing
                  ? SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        semanticsLabel: context.l10n.savingRecording,
                      ),
                    )
                  : const Icon(Icons.send),
            ),
          ],
        ),
      ),
    );
  }
}
