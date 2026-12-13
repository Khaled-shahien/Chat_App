import 'package:file_picker/file_picker.dart';

import '../../chat/domain/attachment.dart';
import '../../chat/presentation/outgoing_uploads.dart';

/// Result of asking the user for a document.
sealed class DocumentPick {
  const DocumentPick();
}

class DocumentPicked extends DocumentPick {
  const DocumentPicked(this.document);
  final PickedDocument document;
}

class DocumentCancelled extends DocumentPick {
  const DocumentCancelled();
}

class DocumentUnsupported extends DocumentPick {
  const DocumentUnsupported(this.name);
  final String name;
}

class DocumentTooLarge extends DocumentPick {
  const DocumentTooLarge(this.name);
  final String name;
}

/// Opens the system file picker filtered to the accepted types. The size is checked before
/// the file is read into memory.
Future<DocumentPick> pickDocument() async {
  final f = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: MediaPolicy.documentExtensions,
  );
  if (f == null) return const DocumentCancelled();
  // Some providers ignore the filter, so the type is checked again by name.
  final mime = MediaPolicy.documentMimeFor(f.name);
  if (mime == null) return DocumentUnsupported(f.name);
  if (await f.xFile.length() > MediaPolicy.maxDocumentBytes) {
    return DocumentTooLarge(f.name);
  }
  final bytes = await f.xFile.readAsBytes();
  return DocumentPicked(
    PickedDocument(
      bytes: bytes,
      name: MediaPolicy.documentName(f.name),
      mime: mime,
    ),
  );
}
