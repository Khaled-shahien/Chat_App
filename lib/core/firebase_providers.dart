import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

/// Injection seams: tests override these with fakes.
final firebaseAuthProvider = Provider<FirebaseAuth>(
  (ref) => FirebaseAuth.instance,
);
final firestoreProvider = Provider<FirebaseFirestore>(
  (ref) => FirebaseFirestore.instance,
);

/// Time-ordered ids (UUIDv7, no dashes) for messages; also the idempotency key.
final idGeneratorProvider = Provider<String Function()>(
  (ref) =>
      () => const Uuid().v7().replaceAll('-', ''),
);
