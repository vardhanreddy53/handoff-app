import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:handoff/core/theme/app_theme.dart';
import 'package:handoff/data/models/user.dart';
import 'package:handoff/features/auth/controllers/auth_controller.dart';
import 'package:handoff/features/auth/screens/complete_profile_screen.dart';
import 'package:handoff/features/auth/screens/enter_code_screen.dart';
import 'package:handoff/features/home/screens/home_screen.dart';
import 'package:handoff/features/profile/controllers/profile_controller.dart';
import 'package:handoff/features/profile/screens/alert_settings_screen.dart';
import 'package:handoff/features/profile/screens/edit_profile_screen.dart';
import 'package:handoff/features/profile/screens/help_screen.dart';
import 'package:handoff/features/profile/screens/profile_screen.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';

import '../helpers.dart';
import '../mocks.dart';

/// Every Sprint 1 screen renders in light and dark themes, at normal and 200%
/// text size, on a small phone, without layout errors (NFR-6).
void main() {
  final screens = <String, Widget>{
    'Home': const HomeScreen(),
    'Profile': const ProfileScreen(),
    'Edit profile': const EditProfileScreen(),
    'Alert settings': const AlertSettingsScreen(),
    'Help': const HelpScreen(),
    'Complete profile': const CompleteProfileScreen(),
    'Enter code': EnterCodeScreen(now: () => testNow),
  };

  for (final MapEntry(key: name, value: screen) in screens.entries) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('$name renders (${dark ? 'dark' : 'light'}, ${scale}x text)', (tester) async {
          tester.view.physicalSize = const Size(360 * 3, 690 * 3);
          tester.view.devicePixelRatio = 3;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

          final service = MockAuthService();
          final users = StreamController<User?>();
          when(service.authChanges()).thenAnswer((_) => users.stream);
          final auth = AuthController(service, clock: () => testNow);
          addTearDown(auth.dispose);
          addTearDown(users.close);
          users.add(testUser(phone: '6175550142'));
          await auth.sendLink('arjun.r@northeastern.edu');

          final router = GoRouter(routes: [GoRoute(path: '/', builder: (_, _) => screen)]);
          await tester.pumpWidget(
            MultiProvider(
              providers: [
                ChangeNotifierProvider.value(value: auth),
                ChangeNotifierProvider(create: (_) => ProfileController(MockProfileService())),
              ],
              child: MaterialApp.router(
                theme: AppTheme.light,
                darkTheme: AppTheme.dark,
                themeMode: dark ? ThemeMode.dark : ThemeMode.light,
                routerConfig: router,
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));

          expect(tester.takeException(), isNull);
          expect(find.byWidget(screen), findsOneWidget);

          // Stop timers (the code screen ticks every second).
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  }
}
