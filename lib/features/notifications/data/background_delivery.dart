import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../../../firebase_options_dev.dart';
import '../domain/push_payload.dart';

/// Runs in the background isolate when a push arrives while the app is closed or in the
/// background. The OS shows the notification itself; this only records that the message reached
/// this device (`lastDeliveredAt`), so the sender's tick can go to delivered. The rules accept
/// only the server time from a member.
Future<void> recordBackgroundDelivery(RemoteMessage message) async {
  final cid = PushPayload.messageConversation(message.data);
  if (cid == null) return;
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    final auth = FirebaseAuth.instance;
    final user =
        auth.currentUser ??
        await auth
            .authStateChanges()
            .first
            .timeout(const Duration(seconds: 5), onTimeout: () => null);
    if (user == null) return;
    await FirebaseFirestore.instance
        .doc('conversations/$cid/members/${user.uid}')
        .update({'lastDeliveredAt': FieldValue.serverTimestamp()})
        .timeout(const Duration(seconds: 15));
  } catch (_) {
    // Best effort: the chat list stamps delivery when the app next opens.
  }
}
