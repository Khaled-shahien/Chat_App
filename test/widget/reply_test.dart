import 'package:chat/features/chat/domain/message.dart';
import 'package:chat/features/chat/presentation/message_bubble.dart';
import 'package:chat/features/chat/presentation/swipe_to_reply.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget app(Widget child, {TextDirection dir = TextDirection.ltr}) =>
    MaterialApp(
      home: Scaffold(
        body: Directionality(
          textDirection: dir,
          child: Center(child: child),
        ),
      ),
    );

void main() {
  group('SwipeToReply', () {
    Future<int> drag(
      WidgetTester tester,
      double dx, {
      TextDirection dir = TextDirection.ltr,
    }) async {
      var replies = 0;
      await tester.pumpWidget(
        app(
          SwipeToReply(
            onReply: () => replies++,
            child: const SizedBox(width: 300, height: 60, child: Text('hello')),
          ),
          dir: dir,
        ),
      );
      await tester.drag(find.text('hello'), Offset(dx, 0));
      await tester.pumpAndSettle();
      return replies;
    }

    testWidgets('a long swipe replies, a short one does not', (tester) async {
      expect(await drag(tester, 120), 1);
      expect(await drag(tester, 30), 0);
      expect(await drag(tester, -120), 0, reason: 'wrong direction');
    });

    testWidgets('right-to-left swipes the other way', (tester) async {
      expect(await drag(tester, -120, dir: TextDirection.rtl), 1);
    });

    testWidgets('no reply action: plain child, no gesture', (tester) async {
      await tester.pumpWidget(
        app(const SwipeToReply(onReply: null, child: Text('x'))),
      );
      expect(find.byType(GestureDetector), findsNothing);
    });
  });

  testWidgets('the quote shows who wrote it and jumps on tap', (tester) async {
    var jumps = 0;
    await tester.pumpWidget(
      app(
        MessageBubble(
          message: Message(
            id: 'm2',
            senderId: 'sara',
            type: MessageType.text,
            text: 'Sure',
            createdAt: DateTime.utc(2026, 12, 14),
            replyTo: const ReplyRef(
              messageId: 'm1',
              senderId: 'me',
              preview: 'Lunch?',
            ),
          ),
          mine: false,
          replyAuthor: 'You',
          onReplyTap: () => jumps++,
        ),
      ),
    );
    expect(find.text('You'), findsOneWidget);
    expect(find.text('Lunch?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('replyQuote_m1')));
    expect(jumps, 1);
  });
}
