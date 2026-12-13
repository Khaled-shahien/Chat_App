import 'safety.dart';

abstract interface class SafetyRepository {
  /// Uids I have blocked. Only my own blocks are readable; whether someone blocked me is not.
  Stream<Set<String>> watchBlocked(String me);

  Future<void> block(String me, String other);
  Future<void> unblock(String me, String other);

  Future<void> report(Report report);
}
