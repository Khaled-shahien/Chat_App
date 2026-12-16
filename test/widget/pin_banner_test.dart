import 'package:chat/features/chat/presentation/pin_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget child) =>
      tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));

  testWidgets('one pin: title, preview, tap and unpin', (tester) async {
    var taps = 0, unpins = 0;
    await pump(
      tester,
      PinnedBanner(
        previews: const ['Meet at 6pm'],
        index: 0,
        onTap: () => taps++,
        onUnpin: () => unpins++,
      ),
    );
    expect(find.text('Pinned message'), findsOneWidget);
    expect(find.text('Meet at 6pm'), findsOneWidget);
    await tester.tap(find.byKey(const Key('pinnedBanner')));
    await tester.tap(find.byKey(const Key('unpinBanner')));
    expect((taps, unpins), (1, 1));
  });

  testWidgets(
    'several pins show which one, wrap around, and hide Unpin when not allowed',
    (tester) async {
      await pump(
        tester,
        PinnedBanner(
          previews: const ['new', 'mid', 'old'],
          index: 4,
          onTap: () {},
        ),
      );
      expect(find.text('Pinned message 2 of 3'), findsOneWidget);
      expect(find.text('mid'), findsOneWidget);
      expect(find.byKey(const Key('unpinBanner')), findsNothing);
      expect(
        find.bySemanticsLabel('Pinned message 2 of 3: mid. Go to message'),
        findsOneWidget,
      );
    },
  );
}
