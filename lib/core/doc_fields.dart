/// Tolerant readers for documents other people's devices wrote.
///
/// The client must not trust their shape: a hard cast on one bad field ends the whole stream,
/// and a chat with one such message would never open again. A field of the wrong type reads as
/// missing instead.
library;

String? textOf(Object? v) => v is String ? v : null;

bool flagOf(Object? v) => v == true;

int? intOf(Object? v) => v is num && v.isFinite ? v.toInt() : null;

Map<Object?, Object?>? mapOf(Object? v) => v is Map ? v : null;

List<Object?> listOf(Object? v) => v is List ? v : const [];

List<String> textsOf(Object? v) => [
  for (final e in listOf(v))
    if (e is String) e,
];
