/// What happened when the OS was asked to open a downloaded document.
enum OpenOutcome { opened, noApp, failed }

/// Local copies of chat documents, and handing them to another app. Behind an interface so
/// widgets can be tested without a device.
abstract interface class DocumentFiles {
  /// Path of an already-downloaded copy of [storagePath], or null.
  Future<String?> cached(String storagePath, String name);

  /// Downloads [url] to the local copy for [storagePath], reporting progress in [0, 1].
  /// Returns the local path.
  Future<String> download(
    String url,
    String storagePath,
    String name, {
    void Function(double progress)? onProgress,
  });

  /// Asks the OS to open [path] with an app that handles [mime].
  Future<OpenOutcome> open(String path, String mime);
}
