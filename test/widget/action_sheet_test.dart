import 'package:chat/core/widgets/action_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // The number of actions on one of my own messages in a chat.
  Future<void> open(WidgetTester tester, Size size) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showActionSheet<int>(
              context: context,
              children: (sheet) => [
                for (var i = 0; i < 10; i++)
                  ListTile(
                    title: Text('Action $i'),
                    onTap: () => Navigator.pop(sheet, i),
                  ),
              ],
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('every action is visible on a 360 x 640 phone', (tester) async {
    await open(tester, const Size(360, 640));
    expect(tester.takeException(), isNull);
    expect(tester.getBottomLeft(find.text('Action 9')).dy, lessThan(640));
    await tester.tap(find.text('Action 9'));
    await tester.pumpAndSettle();
    expect(find.text('Action 9'), findsNothing);
  });

  testWidgets('a very short screen scrolls to the last action', (tester) async {
    await open(tester, const Size(640, 360));
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('Action 9'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Action 9'));
    await tester.pumpAndSettle();
    expect(find.text('Action 9'), findsNothing);
  });
}
