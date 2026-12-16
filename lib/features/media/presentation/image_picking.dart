import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';

import '../../chat/domain/attachment.dart';
import '../../chat/presentation/outgoing_uploads.dart';

/// Result of a pick: images ready to send and how many files were skipped.
typedef PickResult = ({List<PickedImage> images, int skipped});

/// Picks images, resized and re-encoded on device by image_picker, and reads their size.
class ImagePicking {
  ImagePicking([ImagePicker? picker]) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  Future<PickResult> fromGallery() async {
    final files = await _picker.pickMultiImage(
      maxWidth: MediaPolicy.maxImageDimension,
      maxHeight: MediaPolicy.maxImageDimension,
      imageQuality: MediaPolicy.imageQuality,
      limit: MediaPolicy.maxImagesPerSend,
    );
    return _read(files);
  }

  Future<PickResult> fromCamera() async {
    final file = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: MediaPolicy.maxImageDimension,
      maxHeight: MediaPolicy.maxImageDimension,
      imageQuality: MediaPolicy.imageQuality,
    );
    return _read([?file]);
  }

  /// One small photo for a group or a profile: up to 640 px, re-encoded on device.
  Future<PickedImage?> groupPhoto() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 640,
      maxHeight: 640,
      imageQuality: 85,
    );
    if (file == null) return null;
    final r = await _read([file]);
    return r.images.isEmpty ? null : r.images.first;
  }

  Future<PickResult> _read(List<XFile> files) async {
    final images = <PickedImage>[];
    var skipped = 0;
    for (final f in files) {
      final mime = MediaPolicy.imageMimeFor(f.name) ?? f.mimeType;
      if (mime == null ||
          MediaPolicy.imageMimeFor('x.${mime.split('/').last}') == null) {
        skipped++;
        continue;
      }
      final bytes = await f.readAsBytes();
      int? width, height;
      try {
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        width = frame.image.width;
        height = frame.image.height;
        frame.image.dispose();
        codec.dispose();
      } catch (_) {
        // Unknown size only affects the placeholder aspect ratio.
      }
      images.add(
        PickedImage(
          bytes: bytes,
          fileName: f.name,
          mime: mime,
          width: width,
          height: height,
        ),
      );
    }
    return (images: images, skipped: skipped);
  }
}
