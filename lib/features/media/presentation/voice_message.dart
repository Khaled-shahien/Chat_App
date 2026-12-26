import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../chat/domain/attachment.dart';
import '../../chat/presentation/outgoing_uploads.dart';
import 'voice_playback.dart';
import '../../../l10n/l10n.dart';

/// Play button, seekable waveform, time and speed for one voice note.
class VoiceNoteBody extends ConsumerWidget {
  const VoiceNoteBody({
    super.key,
    required this.attachment,
    required this.color,
  });

  final Attachment attachment;

  /// Foreground colour of the bubble it sits in.
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = attachment.storagePath;
    final playback = ref.watch(
      voicePlaybackProvider.select((s) => s.isCurrent(path) ? s : null),
    );
    final notifier = ref.read(voicePlaybackProvider.notifier);
    final known = attachment.durationMs == null
        ? null
        : Duration(milliseconds: attachment.durationMs!);
    final playing = playback?.playing ?? false;
    final loading = playback?.loading ?? false;
    final failed = playback?.error != null;
    final total = playback?.duration ?? known;
    final showPosition =
        playback != null && (playing || playback.position > Duration.zero);
    final clock = MediaPolicy.clock(
      showPosition ? playback.position : total ?? Duration.zero,
    );
    final scheme = Theme.of(context).colorScheme;
    final textStyle = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: color.withValues(alpha: 0.7));

    return Semantics(
      label: context.l10n.voiceMessageLabel(
        MediaPolicy.clock(total ?? Duration.zero),
      ),
      child: SizedBox(
        width: 240,
        child: Row(
          children: [
            SizedBox.square(
              dimension: 44,
              child: loading
                  ? Padding(
                      padding: const EdgeInsets.all(10),
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: color,
                      ),
                    )
                  : IconButton(
                      key: Key('voicePlay_$path'),
                      tooltip: failed
                          ? context.l10n.retry
                          : (playing ? context.l10n.pause : context.l10n.play),
                      onPressed: () =>
                          notifier.toggle(path, knownDuration: known),
                      icon: Icon(
                        failed
                            ? Icons.refresh
                            : (playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded),
                        size: 32,
                        color: color,
                      ),
                    ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  LayoutBuilder(
                    builder: (context, box) {
                      void seek(double dx) =>
                          notifier.seekTo(path, dx / box.maxWidth);
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (d) => seek(d.localPosition.dx),
                        onHorizontalDragUpdate: (d) => seek(d.localPosition.dx),
                        child: SizedBox(
                          height: 32,
                          width: box.maxWidth,
                          child: CustomPaint(
                            painter: WaveformPainter(
                              bars: attachment.waveform,
                              progress: playback?.progress ?? 0,
                              played: scheme.primary,
                              unplayed: color.withValues(alpha: 0.35),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  Row(
                    children: [
                      Text(
                        failed ? context.l10n.couldNotPlay : clock,
                        key: Key('voiceClock_$path'),
                        style: textStyle,
                      ),
                      const Spacer(),
                      if (playback != null && !failed)
                        InkWell(
                          key: const Key('voiceSpeed'),
                          onTap: notifier.cycleSpeed,
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            child: Text(
                              '${_speedLabel(playback.speed)}×',
                              style: textStyle?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _speedLabel(double s) =>
    s == s.roundToDouble() ? s.toStringAsFixed(0) : s.toString();

/// Bars in 0–100; the played share is drawn in [played]. Draws a flat line when empty.
class WaveformPainter extends CustomPainter {
  const WaveformPainter({
    required this.bars,
    required this.progress,
    required this.played,
    required this.unplayed,
  });

  final List<int> bars;
  final double progress;
  final Color played;
  final Color unplayed;

  @override
  void paint(Canvas canvas, Size size) {
    final values = bars.isEmpty
        ? List.filled(MediaPolicy.waveformBars, 8)
        : bars;
    final slot = size.width / values.length;
    final barWidth = (slot * 0.6).clamp(1.5, 4.0);
    final paint = Paint()
      ..strokeWidth = barWidth
      ..strokeCap = StrokeCap.round;
    final mid = size.height / 2;
    for (var i = 0; i < values.length; i++) {
      final x = slot * i + slot / 2;
      final h = (values[i] / 100 * (size.height - barWidth)).clamp(
        2.0,
        size.height - barWidth,
      );
      paint.color = (i + 0.5) / values.length <= progress ? played : unplayed;
      canvas.drawLine(Offset(x, mid - h / 2), Offset(x, mid + h / 2), paint);
    }
  }

  @override
  bool shouldRepaint(WaveformPainter old) =>
      old.progress != progress ||
      old.bars != bars ||
      old.played != played ||
      old.unplayed != unplayed;
}

/// My voice note while it uploads, or after the upload failed.
class UploadingVoice extends StatelessWidget {
  const UploadingVoice({
    super.key,
    required this.upload,
    required this.onRetry,
    required this.onCancel,
  });

  final OutgoingUpload upload;
  final VoidCallback onRetry;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final voice = upload.voice!;
    final color = Theme.of(context).colorScheme.onPrimaryContainer;
    final failed = upload.error != null;
    return SizedBox(
      width: 240,
      child: Row(
        children: [
          SizedBox.square(
            dimension: 44,
            child: failed
                ? IconButton(
                    key: const Key('retryUpload'),
                    tooltip: context.l10n.retryUpload,
                    onPressed: onRetry,
                    icon: Icon(Icons.refresh, color: color),
                  )
                : Padding(
                    padding: const EdgeInsets.all(10),
                    child: CircularProgressIndicator(
                      value: upload.progress > 0 ? upload.progress : null,
                      strokeWidth: 2.5,
                      color: color,
                      semanticsLabel: context.l10n.uploading,
                      semanticsValue: '${(upload.progress * 100).round()}%',
                    ),
                  ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 32,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: WaveformPainter(
                      bars: voice.waveform,
                      progress: 0,
                      played: color,
                      unplayed: color.withValues(alpha: 0.35),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Text(
                      failed
                          ? context.l10n.notSent
                          : MediaPolicy.clock(voice.duration),
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: color.withValues(alpha: 0.7)),
                    ),
                    const Spacer(),
                    if (failed)
                      InkWell(
                        onTap: onCancel,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          child: Text(
                            context.l10n.discard,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: color),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
