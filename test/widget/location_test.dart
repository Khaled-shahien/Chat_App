import 'package:chat/core/written_text.dart';
import 'package:chat/features/chat/domain/location_source.dart';
import 'package:chat/features/chat/domain/shared_location.dart';
import 'package:chat/features/chat/presentation/location_message.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/texts.dart';

class FakeSource implements LocationSource {
  FakeSource(this.fixes);

  /// Returned in order, one per call.
  final List<LocationFix> fixes;
  int calls = 0;
  final opened = <String>[];

  @override
  Future<LocationFix> current() async => fixes[calls++ % fixes.length];

  @override
  Future<void> openAppSettings() async => opened.add('app');

  @override
  Future<void> openLocationSettings() async => opened.add('location');
}

const cairo = SharedLocation(lat: 30.04442, lng: 31.23571, accuracy: 12);

void main() {
  group('LocationPolicy', () {
    test('normalizes to 5 decimals and whole metres', () {
      final l = LocationPolicy.normalize(30.0444212345, 31.2357149, 12.6);
      expect((l.lat, l.lng, l.accuracy), (30.04442, 31.23571, 13.0));
      expect(LocationPolicy.normalize(1, 2, double.nan).accuracy, isNull);
      expect(
        LocationPolicy.normalize(1, 2, 5e6).accuracy,
        LocationPolicy.maxAccuracy,
      );
    });

    test('validity mirrors the rules', () {
      expect(LocationPolicy.isValid(cairo), isTrue);
      expect(
        LocationPolicy.isValid(const SharedLocation(lat: -90, lng: 180)),
        isTrue,
      );
      expect(
        LocationPolicy.isValid(const SharedLocation(lat: 90.1, lng: 0)),
        isFalse,
      );
      expect(
        LocationPolicy.isValid(const SharedLocation(lat: 0, lng: -180.1)),
        isFalse,
      );
      expect(
        LocationPolicy.isValid(const SharedLocation(lat: double.nan, lng: 0)),
        isFalse,
      );
      expect(
        LocationPolicy.isValid(
          const SharedLocation(lat: 0, lng: 0, accuracy: -1),
        ),
        isFalse,
      );
    });

    test('round trip through the stored map; bad data is dropped', () {
      expect(SharedLocation.fromMap(cairo.toMap()), cairo);
      expect(const SharedLocation(lat: 1, lng: 2).toMap(), {
        'lat': 1.0,
        'lng': 2.0,
      });
      expect(
        SharedLocation.fromMap({'lat': 1, 'lng': 2}),
        const SharedLocation(lat: 1, lng: 2),
      );
      expect(SharedLocation.fromMap({'lat': 95, 'lng': 2}), isNull);
      expect(SharedLocation.fromMap({'lat': '1', 'lng': 2}), isNull);
      expect(SharedLocation.fromMap(null), isNull);
    });

    test('labels and the maps link', () {
      expect(LocationPolicy.coordinates(cairo), '30.04442, 31.23571');
      expect(en.accuracy(12), '±12 m');
      expect(en.accuracy(1500), '±1.5 km');
      expect(en.accuracy(25000), '±25 km');
      expect(
        LocationPolicy.mapsUrl(cairo).toString(),
        'https://www.google.com/maps/search/?api=1&query=30.04442%2C31.23571',
      );
    });
  });

  group('LocationConfirmSheet', () {
    Future<Future<SharedLocation?> Function()> pumpSheet(
      WidgetTester tester,
      FakeSource source,
    ) async {
      SharedLocation? result;
      var done = false;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [locationSourceProvider.overrideWithValue(source)],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    result = await showModalBottomSheet<SharedLocation>(
                      context: context,
                      builder: (_) => const LocationConfirmSheet(),
                    );
                    done = true;
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      return () async {
        expect(done, isTrue, reason: 'sheet still open');
        return result;
      };
    }

    testWidgets('shows the point and accuracy, and sends only on Send', (
      tester,
    ) async {
      final source = FakeSource([const LocationFound(cairo)]);
      final result = await pumpSheet(tester, source);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text(ltr('30.04442, 31.23571')), findsOneWidget);
      expect(find.text('Accurate to ±12 m'), findsOneWidget);
      expect(
        find.textContaining('Everyone in this chat will see'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('sendLocation')));
      await tester.pumpAndSettle();
      expect(await result(), cairo);
    });

    testWidgets('cancel sends nothing', (tester) async {
      final result = await pumpSheet(
        tester,
        FakeSource([const LocationFound(cairo)]),
      );
      await tester.pump();
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(await result(), isNull);
    });

    testWidgets('refused, then allowed on Try again', (tester) async {
      final source = FakeSource([
        const LocationDenied(),
        const LocationFound(cairo),
      ]);
      await pumpSheet(tester, source);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(
        find.text('Allow location access to share where you are.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('sendLocation')), findsNothing);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(source.calls, 2);
      expect(find.byKey(const Key('sendLocation')), findsOneWidget);
    });

    testWidgets(
      'service off and permanently refused point to the right settings',
      (tester) async {
        final source = FakeSource([const LocationServiceOff()]);
        await pumpSheet(tester, source);
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(
          find.text('Location is turned off on this device.'),
          findsOneWidget,
        );
        await tester.tap(find.text('Open settings'));
        expect(source.opened, ['location']);

        source.fixes
          ..clear()
          ..add(const LocationDeniedForever());
        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('App settings'));
        expect(source.opened, ['location', 'app']);
      },
    );
  });

  group('LocationBody', () {
    Future<List<Uri>> pumpBody(WidgetTester tester, {bool opens = true}) async {
      final launched = <Uri>[];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            openExternalUrlProvider.overrideWithValue((uri) async {
              launched.add(uri);
              return opens;
            }),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: Center(
                child: LocationBody(location: cairo, color: Colors.black),
              ),
            ),
          ),
        ),
      );
      return launched;
    }

    testWidgets('shows the point and opens it in maps', (tester) async {
      final launched = await pumpBody(tester);
      expect(find.text(ltr('30.04442, 31.23571')), findsOneWidget);
      expect(find.text('±12 m · Open in maps'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Location 30.04442, 31.23571. Open in maps'),
        findsOneWidget,
      );
      await tester.tap(find.text('Location'));
      await tester.pumpAndSettle();
      expect(launched.single, LocationPolicy.mapsUrl(cairo));
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('says so when no app can open maps', (tester) async {
      await pumpBody(tester, opens: false);
      await tester.tap(find.text('Location'));
      await tester.pumpAndSettle();
      expect(find.text('No app on this device can open maps.'), findsOneWidget);
    });
  });
}
