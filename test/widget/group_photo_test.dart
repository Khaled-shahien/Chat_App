import 'dart:async';
import 'dart:typed_data';

import 'package:chat/features/media/presentation/group_photo.dart';
import 'package:chat/features/media/presentation/media_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<ProviderContainer> pump(WidgetTester tester, String? path) async {
    final container = ProviderContainer(
      overrides: [
        signedUrlProvider.overrideWith((ref, p) => Completer<String>().future),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: GroupPhotoAvatar(label: 'Trip', photoPath: path),
          ),
        ),
      ),
    );
    return container;
  }

  testWidgets('no photo shows the group icon', (tester) async {
    await pump(tester, null);
    expect(find.byIcon(Icons.group), findsOneWidget);
  });

  testWidgets('a photo still loading shows the group icon', (tester) async {
    await pump(tester, 'g1/photo/a.jpg');
    expect(find.byIcon(Icons.group), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a photo this device just uploaded shows at once', (
    tester,
  ) async {
    final c = await pump(tester, 'g1/photo/a.jpg');
    c
        .read(localMediaProvider.notifier)
        .put('g1/photo/a.jpg', Uint8List.fromList([1, 2, 3]));
    await tester.pump();
    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<MemoryImage>());
    expect(find.bySemanticsLabel('Trip photo'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
