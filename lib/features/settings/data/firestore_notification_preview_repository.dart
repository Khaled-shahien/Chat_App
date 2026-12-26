import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/firestore_fields.dart';
import '../domain/app_settings.dart';

class FirestoreNotificationPreviewRepository
    implements NotificationPreviewRepository {
  FirestoreNotificationPreviewRepository(this._db);

  final FirebaseFirestore _db;

  @override
  Stream<NotificationPreview> watch(String uid) => _db
      .doc('users/$uid')
      .snapshots()
      .map(
        (s) => NotificationPreview.parse(
          mapOf(s.data()?['settings'])?['notificationPreview'],
        ),
      );

  @override
  Future<void> set(String uid, NotificationPreview preview) async {
    final ref = _db.doc('users/$uid');
    try {
      await ref.update({'settings.notificationPreview': preview.name});
    } on FirebaseException catch (e) {
      if (e.code != 'not-found') rethrow;
      await ref.set({
        'createdAt': FieldValue.serverTimestamp(),
        'settings': {'notificationPreview': preview.name},
      });
    }
  }
}
