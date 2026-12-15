import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:handoff/core/theme/app_theme.dart';
import 'package:handoff/data/models/handoff.dart';
import 'package:handoff/data/models/user.dart';
import 'package:handoff/features/address/controllers/address_controller.dart';
import 'package:handoff/features/address/screens/add_address_screen.dart';
import 'package:handoff/features/auth/controllers/auth_controller.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';

import '../../helpers.dart';
import '../../mocks.dart';
import 'address_controller_test.dart' show joinResult, prediction;
import '../../accessibility.dart';

/// Builds the address screen with a signed-in user and the given controller.
Future<void> pumpScreen(WidgetTester tester, AddressController form, {bool dark = false, double scale = 1}) async {
  tester.view.physicalSize = const Size(360 * 3, 690 * 3);
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final authService = MockAuthService();
  final users = StreamController<User?>();
  when(authService.authChanges()).thenAnswer((_) => users.stream);
  final auth = AuthController(authService, clock: () => testNow);
  addTearDown(auth.dispose);
  addTearDown(users.close);
  users.add(testUser());
  await tester.pump();

  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, _) => const AddAddressScreen()),
    GoRoute(path: '/browse', builder: (_, _) => const Text('Browse screen')),
  ]);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: form),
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
}

void main() {
  late MockAddressService service;

  setUp(() => service = MockAddressService());

  AddressController newForm(HandoffRole role) =>
      AddressController(service, role: role, clock: () => testNow, debounce: Duration.zero);

  // Wireframe 03 renders without layout errors in both themes and at 200% text (NFR-6).
  for (final role in HandoffRole.values) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('renders ${role.name} and meets accessibility guidelines (${dark ? 'dark' : 'light'}, ${scale}x text)', (tester) async {
          final form = newForm(role);
          addTearDown(form.dispose);
          await pumpScreen(tester, form, dark: dark, scale: scale);
          expect(tester.takeException(), isNull);
          await expectMeetsAccessibilityGuidelines(tester);
          expect(find.text(role == HandoffRole.movingOut ? "I'm moving out" : "I'm moving in"), findsOneWidget);
          expect(find.text('Move-out time (Boston)'), role == HandoffRole.movingOut ? findsOneWidget : findsNothing);
        });
      }
    }
  }

  testWidgets('search, pick, unit preview, join, and see units (moving in)', (tester) async {
    when(service.autocomplete(any)).thenAnswer((_) async => [prediction]);
    when(service.resolve(prediction)).thenAnswer((_) async => testSuggestion());
    when(service.join(
      userId: anyNamed('userId'),
      suggestion: anyNamed('suggestion'),
      rawUnit: anyNamed('rawUnit'),
      role: anyNamed('role'),
      moveDate: anyNamed('moveDate'),
    )).thenAnswer((_) async => joinResult(HandoffRole.movingIn, DateTime.utc(2026, 9, 1, 16)));

    final form = newForm(HandoffRole.movingIn);
    addTearDown(form.dispose);
    await pumpScreen(tester, form);

    await tester.enterText(find.widgetWithText(TextField, 'Street address'), '242 Mis');
    await tester.pumpAndSettle();
    await tester.tap(find.text('242 Mission Hill Ave'));
    await tester.pumpAndSettle();
    expect(find.text('242 Mission Hill Ave, Boston, MA 02120'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Apt / Unit'), 'Apt #2');
    await tester.pump();
    expect(find.text('Saved as Unit 2'), findsOneWidget);

    form.setMoveDay(DateTime(2026, 9, 1));
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.textContaining('5 items are listed across 1 unit'), findsOneWidget);
    expect(find.text('Your unit'), findsOneWidget);
    expect(find.text('5 items. They stay in your room'), findsOneWidget);
    await tester.ensureVisible(find.text('See all 5 items'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('See all 5 items'));
    await tester.pumpAndSettle();
    expect(find.text('Browse screen'), findsOneWidget);
  });

  testWidgets('Continue stays disabled until the form is complete', (tester) async {
    final form = newForm(HandoffRole.movingOut);
    addTearDown(form.dispose);
    await pumpScreen(tester, form);

    final button = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue'));
    expect(button.onPressed, isNull);
  });
}
