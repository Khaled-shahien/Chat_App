import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../chat/domain/message.dart';
import '../../chat/presentation/outgoing_uploads.dart';
import 'media_providers.dart';
import '../../../core/written_text.dart';
import '../../../l10n/l10n.dart';

const _maxBubbleImageHeight = 320.0;

/// Image of a sent message: local bytes if this device uploaded it, else a signed URL.
class ChatImage extends ConsumerWidget {
  const ChatImage({super.key, required this.attachment, this.onTap});

  final Attachment attachment;
  final VoidCallback? onTap;

  void _retry(WidgetRef ref) =>
      ref.invalidate(mediaBytesProvider(attachment.storagePath));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final local = ref.watch(
      localMediaProvider.select((m) => m[attachment.storagePath]),
    );
    final Widget image;
    if (local != null) {
      image = Image.memory(local, fit: BoxFit.cover, gaplessPlayback: true);
    } else {
      image = switch (ref.watch(mediaBytesProvider(attachment.storagePath))) {
        AsyncData(:final value) => Image.memory(
          value,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => _Failed(onRetry: () => _retry(ref)),
        ),
        AsyncError() => _Failed(onRetry: () => _retry(ref)),
        _ => const _Placeholder(),
      };
    }
    return _Frame(
      aspectRatio: attachment.aspectRatio,
      child: Semantics(
        image: true,
        label: context.l10n.photo,
        button: onTap != null,
        child: GestureDetector(
          onTap: onTap,
          child: Hero(tag: attachment.storagePath, child: image),
        ),
      ),
    );
  }
}

/// Placeholder bubble content for an image still uploading (or failed).
class UploadingImage extends StatelessWidget {
  const UploadingImage({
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
    final img = upload.image!;
    final ratio = (img.width != null && img.height != null && img.height! > 0)
        ? (img.width! / img.height!).clamp(0.5, 2.0)
        : 4 / 3;
    final failed = upload.error != null;
    return _Frame(
      aspectRatio: ratio,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.memory(img.bytes, fit: BoxFit.cover, gaplessPlayback: true),
          const ColoredBox(color: Colors.black38),
          Center(
            child: failed
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton.filled(
                        key: const Key('retryUpload'),
                        tooltip: context.l10n.retryUpload,
                        onPressed: onRetry,
                        icon: const Icon(Icons.refresh),
                      ),
                      TextButton(
                        onPressed: onCancel,
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                        ),
                        child: Text(context.l10n.discard),
                      ),
                    ],
                  )
                : SizedBox.square(
                    dimension: 48,
                    child: CircularProgressIndicator(
                      value: upload.progress > 0 ? upload.progress : null,
                      color: Colors.white,
                      strokeWidth: 3,
                      semanticsLabel: context.l10n.uploading,
                      semanticsValue: '${(upload.progress * 100).round()}%',
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Frame extends StatelessWidget {
  const _Frame({required this.aspectRatio, required this.child});

  final double aspectRatio;
  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxHeight: _maxBubbleImageHeight),
    child: AspectRatio(
      aspectRatio: aspectRatio,
      child: ClipRRect(borderRadius: BorderRadius.circular(12), child: child),
    ),
  );
}

class _Placeholder extends StatelessWidget {
  const _Placeholder();

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Theme.of(context).colorScheme.surfaceContainerHigh,
    child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
  );
}

class _Failed extends StatelessWidget {
  const _Failed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Theme.of(context).colorScheme.surfaceContainerHigh,
    child: Center(
      child: IconButton(
        tooltip: context.l10n.reloadPhoto,
        onPressed: onRetry,
        icon: const Icon(Icons.broken_image_outlined),
      ),
    ),
  );
}

/// Full-screen, zoomable view of one image.
class ImageViewerScreen extends ConsumerWidget {
  const ImageViewerScreen({super.key, required this.attachment, this.caption});

  final Attachment attachment;
  final String? caption;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Uint8List? local = ref.watch(
      localMediaProvider.select((m) => m[attachment.storagePath]),
    );
    final bytes =
        local ?? ref.watch(mediaBytesProvider(attachment.storagePath)).value;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Expanded(
            child: InteractiveViewer(
              maxScale: 5,
              child: Center(
                child: Hero(
                  tag: attachment.storagePath,
                  child: bytes != null
                      ? Image.memory(bytes, fit: BoxFit.contain)
                      : const CircularProgressIndicator(),
                ),
              ),
            ),
          ),
          if ((caption ?? '').isNotEmpty)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  caption!,
                  textDirection: writtenDirection(caption!),
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
