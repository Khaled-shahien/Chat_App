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
  });

  final String storagePath;
  final String mime;
  final int size;
  final int? width;
  final int? height;
  final String? name;

  bool get isImage => mime.startsWith('image/');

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
      );

  Map<String, Object> toMap() => {
        'storagePath': storagePath,
        'mime': mime,
        'size': size,
        'width': ?width,
        'height': ?height,
        'name': ?name,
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

  static String previewFor(String? caption) {
    final c = caption?.trim() ?? '';
    return c.isEmpty ? '📷 Photo' : '📷 ${c.replaceAll(RegExp(r'\s+'), ' ')}';
  }
}
