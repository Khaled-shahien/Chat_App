/// Metadata of an uploaded file stored on the message (`attachments[]`). The bytes live in
/// the private Supabase bucket under [storagePath] and are fetched through signed URLs.
class Attachment {
  const Attachment({
    required this.storagePath,
    required this.mime,
    required this.size,
    this.width,
    this.height,
    this.name,
    this.durationMs,
    this.waveform = const [],
  });

  final String storagePath;
  final String mime;
  final int size;
  final int? width;
  final int? height;
  final String? name;

  /// Voice notes: length, and loudness bars (0–100) drawn in the bubble.
  final int? durationMs;
  final List<int> waveform;

  bool get isImage => mime.startsWith('image/');
  bool get isAudio => mime.startsWith('audio/');

  /// Width / height, clamped so extreme panoramas still render as a readable bubble.
  double get aspectRatio {
    final w = width, h = height;
    if (w == null || h == null || w <= 0 || h <= 0) return 4 / 3;
    return (w / h).clamp(0.5, 2.0);
  }

  factory Attachment.fromMap(Map<String, dynamic> m) => Attachment(
    storagePath: m['storagePath'] as String? ?? '',
    mime: m['mime'] as String? ?? 'application/octet-stream',
    size: (m['size'] as num?)?.toInt() ?? 0,
    width: (m['width'] as num?)?.toInt(),
    height: (m['height'] as num?)?.toInt(),
    name: m['name'] as String?,
    durationMs: (m['durationMs'] as num?)?.toInt(),
    waveform: [
      for (final v in (m['waveform'] as List?) ?? const [])
        if (v is num) v.toInt().clamp(0, 100),
    ],
  );

  Map<String, Object> toMap() => {
    'storagePath': storagePath,
    'mime': mime,
    'size': size,
    'width': ?width,
    'height': ?height,
    'name': ?name,
    'durationMs': ?durationMs,
    if (waveform.isNotEmpty) 'waveform': waveform,
  };
}

/// Client mirror of `supabase/functions/_shared/media_policy.ts` for early, friendly errors.
abstract final class MediaPolicy {
  static const maxImageBytes = 15 * 1024 * 1024;
  static const maxImagesPerSend = 10;

  /// Long edge after on-device resize; keeps uploads small on the free tier.
  static const maxImageDimension = 1600.0;
  static const imageQuality = 80;

  static const _imageTypes = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
    'gif': 'image/gif',
    'heic': 'image/heic',
  };

  /// MIME type for an image file name, or null when it is not an accepted image.
  static String? imageMimeFor(String fileName) {
    final dot = fileName.lastIndexOf('.');
    if (dot < 0) return null;
    return _imageTypes[fileName.substring(dot + 1).toLowerCase()];
  }

  // ---- Voice notes ----
  static const voiceMime = 'audio/mp4';
  static const voiceFileName = 'voice.m4a';
  static const maxVoiceBytes = 10 * 1024 * 1024;
  static const maxVoiceDuration = Duration(minutes: 15);

  /// Shorter recordings are treated as an accidental tap and discarded.
  static const minVoiceDuration = Duration(seconds: 1);
  static const waveformBars = 40;

  /// `m:ss`, or `h:mm:ss` past an hour.
  static String clock(Duration d) {
    final s = d.inSeconds;
    final mm = (s ~/ 60) % 60, ss = (s % 60).toString().padLeft(2, '0');
    return s >= 3600
        ? '${s ~/ 3600}:${mm.toString().padLeft(2, '0')}:$ss'
        : '$mm:$ss';
  }

  static String voicePreview(int? durationMs) => durationMs == null
      ? '🎤 Voice message'
      : '🎤 Voice message (${clock(Duration(milliseconds: durationMs))})';

  /// Resamples recorded levels (dBFS, about -60 silence … 0 loudest) to [bars] values in 0–100.
  static List<int> waveformFrom(List<double> dbfs, {int bars = waveformBars}) {
    if (dbfs.isEmpty) return const [];
    // NaN / -infinity (digital silence on some devices) count as silence.
    int norm(double db) => db.isFinite
        ? (((db.clamp(-60.0, 0.0) + 60) / 60) * 100).round()
        : (db > 0 ? 100 : 0);
    return [
      for (var i = 0; i < bars; i++)
        () {
          // Peak of the slice that maps to this bar, so short words stay visible.
          final from = i * dbfs.length ~/ bars;
          final to = ((i + 1) * dbfs.length ~/ bars).clamp(
            from + 1,
            dbfs.length,
          );
          return norm(dbfs.sublist(from, to).reduce((a, b) => a > b ? a : b));
        }(),
    ];
  }

  static String previewFor(String? caption) {
    final c = caption?.trim() ?? '';
    return c.isEmpty ? '📷 Photo' : '📷 ${c.replaceAll(RegExp(r'\s+'), ' ')}';
  }
}
