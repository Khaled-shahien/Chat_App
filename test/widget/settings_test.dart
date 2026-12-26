import 'package:chat/app/router.dart';
import 'package:chat/features/settings/data/settings_store.dart';
import 'package:chat/features/settings/domain/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_chat.dart';

void main() {
  Future<void> choose<T>(WidgetTester tester, String key, T option) async {
    await tester.tap(find.byKey(Key(key)));
    await settle(tester);
    await tester.tap(find.byKey(ValueKey<T>(option)));
    await settle(tester);
  }

  testWidgets(
    'the language changes at once, also for the server, and is kept',
    (tester) async {
      final chat = FakeChat();
      await pumpChatApp(tester, chat, location: '/settings');
      expect(chat.push.language, 'en');

      await choose(tester, 'settingsLanguage', AppLanguage.arabic);
      expect(find.text('الإعدادات'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('الإعدادات'))),
        TextDirection.rtl,
      );
      expect(chat.push.language, 'ar');
      expect((await SettingsStore.load()).language, AppLanguage.arabic);

      await choose(tester, 'settingsLanguage', AppLanguage.english);
      expect(find.text('Settings'), findsOneWidget);
    },
  );

  testWidgets('the theme changes at once and is kept', (tester) async {
    await pumpChatApp(tester, FakeChat(), location: '/settings');
    Brightness shown() =>
        Theme.of(tester.element(find.text('Settings'))).brightness;
    expect(shown(), Brightness.light);
    await choose(tester, 'settingsTheme', ThemeMode.dark);
    expect(shown(), Brightness.dark);
    expect((await SettingsStore.load()).theme, ThemeMode.dark);
  });

  testWidgets('what notifications show is saved in the account', (
    tester,
  ) async {
    final chat = FakeChat();
    await pumpChatApp(tester, chat, location: '/settings');
    expect(find.text('Name and message'), findsOneWidget);
    await choose(tester, 'settingsPreview', NotificationPreview.senderOnly);
    expect(chat.previews.stored, NotificationPreview.senderOnly);
    expect(find.text('Name only'), findsOneWidget);
  });

  testWidgets('follows a phone set to Arabic', (tester) async {
    tester.platformDispatcher.localesTestValue = const [
      Locale('fr'),
      Locale('ar', 'EG'),
    ];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await pumpChatApp(tester, FakeChat());
    expect(find.text('المحادثات'), findsOneWidget);
    // The phone's language changes while the app is open.
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'GB')];
    await settle(tester);
    expect(find.text('Chats'), findsOneWidget);
  });

  test('damaged values read as the defaults', () async {
    SharedPreferences.setMockInitialValues({
      'settings.theme': 'purple',
      'settings.language': '',
    });
    expect(await SettingsStore.load(), const AppSettings());
    expect(NotificationPreview.parse(4), NotificationPreview.full);
    expect(NotificationPreview.parse('generic'), NotificationPreview.generic);
  });

  testWidgets('every screen opens in Arabic, on a small phone and with large '
      'text', (tester) async {
    final chat = FakeChat();
    final direct = chat.addDirect('sara', texts: ['مرحبا', 'Hello']);
    final group = chat.addGroup(inviteCode: 'ABCDEFGH2345');
    tester.platformDispatcher.localesTestValue = const [Locale('ar')];
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    for (final location in [
      '/settings',
      '/privacy',
      '/privacy/blocked',
      '/profile',
      '/starred',
      '/new-chat',
      '/new-group',
      Routes.conversation(direct),
      Routes.conversation(group),
      '${Routes.conversation(group)}/info',
    ]) {
      await pumpChatApp(
        tester,
        chat,
        location: location,
        size: const Size(320, 568),
      );
      expect(tester.takeException(), isNull, reason: location);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
