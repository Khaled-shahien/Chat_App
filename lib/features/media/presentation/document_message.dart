import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../chat/domain/attachment.dart';
import '../../chat/presentation/outgoing_uploads.dart';
import '../data/device_document_files.dart';
import '../domain/document_files.dart';
import 'media_providers.dart';
import '../../../l10n/l10n.dart';

final documentFilesProvider = Provider<DocumentFiles>(
  (ref) => DeviceDocumentFiles(),
);

/// Why a document could not be shown.
enum DocumentProblem { noApp, cannotOpen, downloadFailed }

/// Download progress of one document; null when not downloading.
class DocumentOpening extends Notifier<double?> {
  DocumentOpening(this.storagePath);

  final String storagePath;

  @override
  double? build() => null;

  /// Downloads once (then reuses the local copy) and hands the file to another app.
  /// Returns why it could not be opened, else null.
  Future<DocumentProblem?> open(Attachment a) async {
    if (state != null) return null; // already downloading
    final files = ref.read(documentFilesProvider);
    final name = a.name ?? 'file';
    try {
      var path = await files.cached(storagePath, name);
      if (path == null) {
        state = 0;
        final url =
            (await ref.read(mediaRepositoryProvider).downloadUrl(storagePath))
                .url;
        path = await files.download(
          url,
          storagePath,
          name,
          onProgress: (p) {
            if (ref.mounted && p - (state ?? 0) >= 0.02) state = p;
          },
        );
      }
      if (ref.mounted) state = null;
      return switch (await files.open(path, a.mime)) {
        OpenOutcome.opened => null,
        OpenOutcome.noApp => DocumentProblem.noApp,
        OpenOutcome.failed => DocumentProblem.cannotOpen,
      };
    } catch (_) {
      if (ref.mounted) state = null;
      return DocumentProblem.downloadFailed;
    }
  }
}

final documentOpeningProvider = NotifierProvider.autoDispose
    .family<DocumentOpening, double?, String>(DocumentOpening.new);

/// Icon, name and size of a document; tap to download and open it.
class DocumentBody extends ConsumerWidget {
  const DocumentBody({
    super.key,
    required this.attachment,
    required this.color,
  });

  final Attachment attachment;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = attachment.storagePath;
    final progress = ref.watch(documentOpeningProvider(path));
    return _DocumentRow(
      key: Key('document_$path'),
      name: attachment.name ?? 'file',
      size: attachment.size,
      color: color,
      trailing: progress == null
          ? Icon(Icons.download_outlined, color: color.withValues(alpha: 0.7))
          : CircularProgressIndicator(
              value: progress > 0 ? progress : null,
              strokeWidth: 2.5,
              color: color,
              semanticsLabel: context.l10n.downloading,
              semanticsValue: '${(progress * 100).round()}%',
            ),
      onTap: () async {
        final messenger = ScaffoldMessenger.of(context);
        final l = context.l10n;
        final problem = await ref
            .read(documentOpeningProvider(path).notifier)
            .open(attachment);
        if (problem != null) {
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(switch (problem) {
                  DocumentProblem.noApp => l.noAppFor(
                    l.documentType(attachment.name),
                  ),
                  DocumentProblem.cannotOpen => l.couldNotOpenFile,
                  DocumentProblem.downloadFailed => l.downloadFailed,
                }),
              ),
            );
        }
      },
    );
  }
}

/// My document while it uploads, or after the upload failed.
class UploadingDocument extends StatelessWidget {
  const UploadingDocument({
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
    final doc = upload.document!;
    final color = Theme.of(context).colorScheme.onPrimaryContainer;
    final failed = upload.error != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _DocumentRow(
          name: doc.name,
          size: doc.bytes.length,
          color: color,
          trailing: failed
              ? IconButton(
                  key: const Key('retryUpload'),
                  tooltip: context.l10n.retryUpload,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: onRetry,
                  icon: Icon(Icons.refresh, color: color),
                )
              : CircularProgressIndicator(
                  value: upload.progress > 0 ? upload.progress : null,
                  strokeWidth: 2.5,
                  color: color,
                  semanticsLabel: context.l10n.uploading,
                  semanticsValue: '${(upload.progress * 100).round()}%',
                ),
        ),
        if (failed)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 2, 8, 0),
            child: Row(
              children: [
                Text(
                  context.l10n.notSent,
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: color),
                ),
                const Spacer(),
                TextButton(
                  onPressed: onCancel,
                  child: Text(context.l10n.discard),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _DocumentRow extends StatelessWidget {
  const _DocumentRow({
    super.key,
    required this.name,
    required this.size,
    required this.color,
    required this.trailing,
    this.onTap,
  });

  final String name;
  final int size;
  final Color color;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final label = context.l10n.documentType(name);
    final (icon, tint) = _style(label, Theme.of(context).colorScheme);
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: onTap != null,
      label: context.l10n.documentLabel(name, MediaPolicy.humanSize(size)),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 260,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 48,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(icon, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$label · ${MediaPolicy.humanSize(size)}',
                      style: text.labelSmall?.copyWith(
                        color: color.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox.square(dimension: 28, child: Center(child: trailing)),
            ],
          ),
        ),
      ),
    );
  }

  static (IconData, Color) _style(String label, ColorScheme scheme) =>
      switch (label) {
        'PDF' => (Icons.picture_as_pdf_outlined, const Color(0xFFC62828)),
        'DOC' ||
        'DOCX' => (Icons.description_outlined, const Color(0xFF1565C0)),
        'XLSX' => (Icons.table_chart_outlined, const Color(0xFF2E7D32)),
        'PPTX' => (Icons.slideshow_outlined, const Color(0xFFD84315)),
        'ZIP' => (Icons.folder_zip_outlined, const Color(0xFF6D4C41)),
        _ => (Icons.article_outlined, scheme.outline),
      };
}
