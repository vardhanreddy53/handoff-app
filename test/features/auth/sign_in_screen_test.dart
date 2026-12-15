import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:handoff/app/routes.dart';
import 'package:handoff/core/theme/app_theme.dart';
import 'package:handoff/data/models/user.dart';
import 'package:handoff/features/auth/controllers/auth_controller.dart';
import 'package:handoff/features/auth/screens/sign_in_screen.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';

import '../../mocks.dart';
import '../../accessibility.dart';

void main() {
  late MockAuthService service;
  late AuthController controller;

  setUp(() {
    service = MockAuthService();
    when(service.authChanges()).thenAnswer((_) => StreamController<User?>().stream);
    controller = AuthController(service);
  });

  tearDown(() => controller.dispose());

  Future<void> pumpScreen(WidgetTester tester) async {
    final router = GoRouter(
      initialLocation: Routes.signIn,
      routes: [
        GoRoute(path: Routes.signIn, builder: (_, _) => const SignInScreen()),
        GoRoute(path: Routes.enterCode, builder: (_, _) => const Scaffold(body: Text('code screen'))),
        GoRoute(path: Routes.help, builder: (_, _) => const Scaffold(body: Text('help screen'))),
      ],
    );
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
  }

  FilledButton sendButton(WidgetTester tester) =>
      tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Email me a sign-in link'));

  testWidgets('shows @northeastern.edu after the field, so only the username is typed', (tester) async {
    await pumpScreen(tester);
    expect(find.text('@northeastern.edu'), findsOneWidget);
  });

  testWidgets('button stays off until a username is entered', (tester) async {
    await pumpScreen(tester);
    expect(sendButton(tester).onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'arjun.r');
    await tester.pump();
    expect(sendButton(tester).onPressed, isNotNull);
  });

  testWidgets('typing @ shows an error right away (US-1)', (tester) async {
    await pumpScreen(tester);

    await tester.enterText(find.byType(TextField), 'arjun@gmail.com');
    await tester.pump();

    expect(find.text('Type only the part before @northeastern.edu.'), findsOneWidget);
    expect(sendButton(tester).onPressed, isNull);
  });

  testWidgets('a pasted Northeastern email is trimmed to the username', (tester) async {
    await pumpScreen(tester);

    await tester.enterText(find.byType(TextField), 'arjun.r@northeastern.edu');
    await tester.pump();

    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'arjun.r');
    expect(sendButton(tester).onPressed, isNotNull);
  });

  testWidgets('sends the link to username@northeastern.edu and opens the code screen', (tester) async {
    await pumpScreen(tester);

    await tester.enterText(find.byType(TextField), 'Arjun.R');
    await tester.pump();
    await tester.tap(find.text('Email me a sign-in link'));
    await tester.pumpAndSettle();

    verify(service.sendSignInLink('arjun.r@northeastern.edu'));
    expect(find.text('code screen'), findsOneWidget);
  });

  testWidgets('works at 200% text size without overflow and meets accessibility guidelines (NFR-6)', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await pumpScreen(tester);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await expectMeetsAccessibilityGuidelines(tester);
  });
}
