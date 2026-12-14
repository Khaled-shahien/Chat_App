import 'dart:typed_data';

import 'package:chat/features/auth/presentation/auth_providers.dart';
import 'package:chat/features/media/domain/media_repository.dart';
import 'package:chat/features/media/presentation/media_providers.dart';
import 'package:chat/features/profile/domain/profile.dart';
import 'package:chat/features/profile/domain/profile_repository.dart';
import 'package:chat/features/profile/presentation/profile_photo.dart';
import 'package:chat/features/profile/presentation/profile_providers.dart';
import 'package:chat/features/profile/presentation/profile_screen.dart';
import 'package:chat/features/safety/presentation/safety_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const sara = Profile(
  uid: 'sara',
  displayName: 'Sara Ali',
  username: 'sara',
  photoPath: 'profiles/sara/a.jpg',
);

class RecordingProfiles implements ProfileRepository {
  final calls = <String>[];

  @override
  Future<void> setPhoto(String uid, {String? path}) async => calls.add('$uid:${path ?? 'none'}');

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class FakeProfilePhotos implements ProfilePhotoStore {
  int cleaned = 0;

  @override
  Future<void> cleanupProfilePhotos() async => cleaned++;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  group('UserAvatar', () {
    Future<ProviderContainer> pump(
      WidgetTester tester, {
      Set<String> blocked = const {},
      Future<String> Function(String path)? url,
    }) async {
      final container = ProviderContainer(
        overrides: [
          profileProvider.overrideWith((ref, uid) => Stream.value(sara)),
          blockedUidsProvider.overrideWith((ref) => Stream.value(blocked)),
          signedUrlProvider.overrideWith(
            (ref, p) => url?.call(p) ?? Future.value('https://example.invalid/$p'),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(localMediaProvider.notifier).put(sara.photoPath!, Uint8List.fromList([1, 2]));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(body: UserAvatar(uid: 'sara', label: 'Sara Ali')),
          ),
        ),
      );
      await tester.pump();
      return container;
    }

    testWidgets('shows the user\'s photo', (tester) async {
      await pump(tester);
      expect(tester.widget<Image>(find.byType(Image)).image, isA<MemoryImage>());
      expect(find.bySemanticsLabel('Sara Ali photo'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('someone I blocked shows initials only', (tester) async {
      await pump(tester, blocked: {'sara'});
      expect(find.byType(Image), findsNothing);
      expect(find.text('SA'), findsOneWidget);
    });

    testWidgets('a refused photo shows initials and is not asked for again at once', (
      tester,
    ) async {
      var asked = 0;
      final c = ProviderContainer(
        overrides: [
          profileProvider.overrideWith(
            (ref, uid) => Stream.value(
              const Profile(
                uid: 'sara',
                displayName: 'Sara Ali',
                username: 'sara',
                photoPath: 'profiles/sara/b.jpg',
              ),
            ),
          ),
          blockedUidsProvider.overrideWith((ref) => Stream.value(const {})),
          signedUrlProvider.overrideWith((ref, p) async {
            asked++;
            throw StateError('403');
          }),
        ],
      );
      addTearDown(c.dispose);
      Widget app() => UncontrolledProviderScope(
        container: c,
        child: const MaterialApp(
          home: Scaffold(body: UserAvatar(uid: 'sara', label: 'Sara Ali')),
        ),
      );
      await tester.pumpWidget(app());
      await tester.pump();
      await tester.pump();
      expect(find.text('SA'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      await tester.pumpWidget(app());
      await tester.pump();
      expect(find.text('SA'), findsOneWidget);
      expect(asked, 1);
      c.dispose();
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('ProfileScreen', () {
    Future<(RecordingProfiles, FakeProfilePhotos)> pump(WidgetTester tester, Profile me) async {
      final profiles = RecordingProfiles();
      final photos = FakeProfilePhotos();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUidProvider.overrideWithValue(me.uid),
            myProfileProvider.overrideWithValue(AsyncData(me)),
            profileRepositoryProvider.overrideWithValue(profiles),
            profilePhotoStoreProvider.overrideWithValue(photos),
            signedUrlProvider.overrideWith((ref, p) async => 'https://example.invalid/$p'),
          ],
          child: const MaterialApp(home: ProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();
      return (profiles, photos);
    }

    testWidgets('shows name and username; no photo offers choose only', (tester) async {
      await pump(tester, const Profile(uid: 'me', displayName: 'Me Too', username: 'me_too'));
      expect(find.text('Me Too'), findsOneWidget);
      expect(find.text('@me_too'), findsOneWidget);
      await tester.tap(find.byKey(const Key('changeProfilePhoto')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chooseProfilePhoto')), findsOneWidget);
      expect(find.byKey(const Key('removeProfilePhoto')), findsNothing);
    });

    testWidgets('removing the photo saves it and cleans old files', (tester) async {
      final (profiles, photos) = await pump(tester, sara);
      await tester.tap(find.byKey(const Key('changeProfilePhoto')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('removeProfilePhoto')));
      await tester.pumpAndSettle();
      expect(profiles.calls, ['sara:none']);
      expect(photos.cleaned, 1);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
