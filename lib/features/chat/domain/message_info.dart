import '../../conversations/domain/conversation.dart';
import 'message.dart';

/// Who got how far with one of my messages, for the message info view and ticks.
abstract final class MessageInfo {
  /// The other members the message was sent to: people who joined later never received it.
  static List<MemberState> audience(Message m, Iterable<MemberState> others) =>
      [
        for (final o in others)
          if (o.joinedAt == null ||
              m.createdAt == null ||
              !o.joinedAt!.isAfter(m.createdAt!))
            o,
      ];

  /// [audience] grouped by receipt, each group in the given order.
  static Map<Receipt, List<MemberState>> byReceipt(
    Message m,
    Iterable<MemberState> others,
  ) {
    final out = {for (final r in Receipt.values) r: <MemberState>[]};
    for (final o in audience(m, others)) {
      out[m.receiptFor(deliveredAt: o.lastDeliveredAt, readAt: o.lastReadAt)]!
          .add(o);
    }
    return out;
  }

  /// Info is for my own sent messages only (not pending, deleted or system lines).
  static bool canShow(Message m, {required String me}) =>
      m.senderId == me &&
      !m.pending &&
      m.createdAt != null &&
      !m.deletedForEveryone &&
      m.type != MessageType.system;
}
