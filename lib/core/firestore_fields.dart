import 'package:cloud_firestore/cloud_firestore.dart';

export 'doc_fields.dart';

/// A stored time, or null when the field is missing, still pending or not a time.
DateTime? timeOf(Object? v) => v is Timestamp ? v.toDate() : null;
