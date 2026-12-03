import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:handoff/core/theme/app_theme.dart';
import 'package:handoff/core/theme/theme_controller.dart';
import 'package:handoff/data/models/user.dart';
import 'package:handoff/features/auth/controllers/auth_controller.dart';
import 'package:handoff/features/profile/screens/profile_screen.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';

import '../../helpers.dart';
import '../../mocks.dart';

void main() {
  group('ThemeController (NFR-6)', () {
    test('follows the phone until a choice is made, and remembers it', () async {
      String? stored;
      final c = ThemeController(load: () async => stored, save: (v) async => stored = v);
      addTearDown(c.dispose);
      await pumpEventQueue();
      expect(c.mode, ThemeMode.system);

      await c.setMode(ThemeMode.dark);
      expect([c.mode, stored], [ThemeMode.dark, 'dark']);

      final restarted = ThemeController(load: () async => stored, save: (v) async => stored = v);
      addTearDown(restarted.dispose);
      await pumpEventQueue();
      expect(restarted.mode, ThemeMode.dark);
    });

    test('bad or unreadable storage keeps System; a failed save still applies', () async {
      final junk = ThemeController(load: () async => 'purple', save: (_) async {});
      final broken = ThemeController(load: () async => throw Exception('no storage'), save: (_) async => throw Exception('full'));
      addTearDown(junk.dispose);
      addTearDown(broken.dispose);
      await pumpEventQueue();
      expect([junk.mode, broken.mode], [ThemeMode.system, ThemeMode.system]);

      await broken.setMode(ThemeMode.light);
      expect(broken.mode, ThemeMode.light);
      expect(ThemeController.label(ThemeMode.light), 'Light');
    });
  });

  testWidgets('Profile → Appearance switches the app to Dark right away', (tester) async {
    final authService = MockAuthService();
    final users = StreamController<User?>();
    when(authService.authChanges()).thenAnswer((_) => users.stream);
    final auth = AuthController(authService, clock: () => testNow);
    final themes = ThemeController(load: () async => null, save: (_) async {});
    addTearDown(auth.dispose);
    addTearDown(themes.dispose);
    addTearDown(() => unawaited(users.close()));
    users.add(testUser());
    await tester.pump();

    final router = GoRouter(routes: [GoRoute(path: '/', builder: (_, _) => const ProfileScreen())]);
    addTearDown(router.dispose);
    await tester.pumpWidget(MultiProvider(
      providers: [ChangeNotifierProvider.value(value: auth), ChangeNotifierProvider.value(value: themes)],
      child: Builder(
        builder: (context) => MaterialApp.router(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: context.watch<ThemeController>().mode,
          routerConfig: router,
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('System'), findsOneWidget);
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    expect(themes.mode, ThemeMode.dark);
    expect(Theme.of(tester.element(find.byType(ProfileScreen))).brightness, Brightness.dark);
    expect(find.text('Dark'), findsOneWidget, reason: 'the row shows the choice');
  });
}
