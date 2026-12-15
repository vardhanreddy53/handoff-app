import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:handoff/core/theme/app_theme.dart';
import 'package:handoff/core/theme/theme_controller.dart';
import 'package:handoff/core/utils/time_formatter.dart';
import 'package:handoff/data/models/handoff.dart';
import 'package:handoff/data/models/user.dart';
import 'package:handoff/features/auth/controllers/auth_controller.dart';
import 'package:handoff/features/auth/screens/complete_profile_screen.dart';
import 'package:handoff/features/auth/screens/enter_code_screen.dart';
import 'package:handoff/features/home/controllers/home_controller.dart';
import 'package:handoff/features/home/screens/home_screen.dart';
import 'package:handoff/features/profile/controllers/profile_controller.dart';
import 'package:handoff/features/profile/screens/edit_profile_screen.dart';
import 'package:handoff/features/profile/screens/help_screen.dart';
import 'package:handoff/features/profile/screens/profile_screen.dart';
import 'package:handoff/services/chat_service.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';

import '../helpers.dart';
import '../mocks.dart';
import '../accessibility.dart';

/// Every Sprint 1 screen renders in light and dark themes, at normal and 200%
/// text size, on a small phone, without layout errors (NFR-6).
void main() {
  final screens = <String, Widget>{
    'Home': HomeScreen(now: () => TimeFormatter.bostonToUtc(2026, 8, 29, 12)),
    'Profile': const ProfileScreen(),
    'Edit profile': const EditProfileScreen(),
    'Help': const HelpScreen(),
    'Complete profile': const CompleteProfileScreen(),
    'Enter code': EnterCodeScreen(now: () => testNow),
  };

  for (final MapEntry(key: name, value: screen) in screens.entries) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('$name renders and meets accessibility guidelines (${dark ? 'dark' : 'light'}, ${scale}x text)', (tester) async {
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
          users.add(testUser(phone: '6175550142')..timeZone = 'Asia/Kolkata');
          // Two handoffs, one moving out soon, so Home shows full cards with the expiry warning.
          final addresses = MockAddressService();
          when(addresses.watchHandoffs(any)).thenAnswer((_) => Stream.value([
                Handoff(
                  id: 'out',
                  userId: 'u1',
                  addressId: 'a',
                  unitId: 'a_5',
                  role: HandoffRole.movingOut,
                  moveDate: TimeFormatter.bostonToUtc(2026, 8, 31, 18),
                  addressLabel: '75 Peterborough St',
                  unitLabel: 'Unit BASEMENT',
                  createdAt: testNow,
                ),
                Handoff(
                  id: 'in',
                  userId: 'u1',
                  addressId: 'b',
                  unitId: 'b_2',
                  role: HandoffRole.movingIn,
                  moveDate: TimeFormatter.bostonToUtc(2026, 9, 1, 12),
                  addressLabel: '242 Mission Hill Ave',
                  unitLabel: 'Unit 2',
                  createdAt: testNow,
                ),
              ]));
          await auth.sendLink('arjun.r@northeastern.edu');

          final router = GoRouter(routes: [GoRoute(path: '/', builder: (_, _) => screen)]);
          await tester.pumpWidget(
            MultiProvider(
              providers: [
                ChangeNotifierProvider.value(value: auth),
                ChangeNotifierProvider(create: (_) => ProfileController(MockProfileService())),
                ChangeNotifierProvider(create: (_) => ThemeController(load: () async => null, save: (_) async {})),
                ChangeNotifierProvider(
                  create: (_) => HomeController(addresses, handoffService: MockHandoffService(), userId: 'u1'),
                ),
                Provider<ChatService>.value(value: MockChatService()),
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
          await expectMeetsAccessibilityGuidelines(tester);
          expect(find.byWidget(screen), findsOneWidget);

          // Stop timers (the code screen ticks every second).
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  }
}
