import '../../../core/doc_fields.dart';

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
  bool get isDocument => !isImage && !isAudio;

  /// Width / height, clamped so extreme panoramas still render as a readable bubble.
  double get aspectRatio {
    final w = width, h = height;
    if (w == null || h == null || w <= 0 || h <= 0) return 4 / 3;
    return (w / h).clamp(0.5, 2.0);
  }

  /// The same file metadata stored at another path (a forwarded copy).
  Attachment withPath(String path) => Attachment(
    storagePath: path,
    mime: mime,
    size: size,
    width: width,
    height: height,
    name: name,
    durationMs: durationMs,
    waveform: waveform,
  );

  factory Attachment.fromMap(Map<Object?, Object?> m) => Attachment(
    storagePath: textOf(m['storagePath']) ?? '',
    mime: textOf(m['mime']) ?? 'application/octet-stream',
    size: intOf(m['size']) ?? 0,
    width: intOf(m['width']),
    height: intOf(m['height']),
    name: textOf(m['name']),
    durationMs: intOf(m['durationMs']),
    waveform: [
      for (final v in listOf(m['waveform']))
        if (v is num && v.isFinite) v.toInt().clamp(0, 100),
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

  // ---- Documents (mirrors the bucket allow-list) ----
  static const maxDocumentBytes = 50 * 1024 * 1024;

  /// Longest name kept for display; the storage path uses a server-sanitised copy.
  static const maxDocumentNameLength = 120;

  static const _documentTypes = {
    'pdf': 'application/pdf',
    'doc': 'application/msword',
    'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'zip': 'application/zip',
    'txt': 'text/plain',
  };

  /// Extensions offered in the file picker.
  static List<String> get documentExtensions => _documentTypes.keys.toList();

  /// MIME type for an accepted document name, or null when the type is not allowed.
  static String? documentMimeFor(String fileName) {
    final dot = fileName.lastIndexOf('.');
    if (dot < 0 || dot == fileName.length - 1) return null;
    return _documentTypes[fileName.substring(dot + 1).toLowerCase()];
  }

  /// Display name: one line, trimmed, shortened in the middle so the extension stays.
  static String documentName(String fileName) {
    final one = fileName
        .replaceAll(RegExp(r'[\u0000-\u001f\u007f]+'), ' ')
        .trim();
    if (one.length <= maxDocumentNameLength) return one.isEmpty ? 'file' : one;
    const keep = maxDocumentNameLength - 1;
    final dot = one.lastIndexOf('.');
    final ext = dot > 0 && one.length - dot <= 10 ? one.substring(dot) : '';
    return '${one.substring(0, keep - ext.length)}…$ext';
  }

  /// The type of a document from its name, e.g. `PDF`, `DOCX`; null when the name has none.
  static String? documentExtension(String? fileName) {
    final name = fileName ?? '';
    final dot = name.lastIndexOf('.');
    return dot < 0 ? null : name.substring(dot + 1).toUpperCase();
  }

  /// `512 B`, `1.4 KB`, `12 MB`.
  static String humanSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    const units = ['KB', 'MB', 'GB'];
    var v = bytes / 1024;
    var u = 0;
    while (v >= 1024 && u < units.length - 1) {
      v /= 1024;
      u++;
    }
    return '${v < 10 ? v.toStringAsFixed(1) : v.round()} ${units[u]}';
  }

  static String documentPreview(String? name) => '📄 ${name ?? 'Document'}';

  static String previewFor(String? caption) {
    final c = caption?.trim() ?? '';
    return c.isEmpty ? '📷 Photo' : '📷 ${c.replaceAll(RegExp(r'\s+'), ' ')}';
  }
}
