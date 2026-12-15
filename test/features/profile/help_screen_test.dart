import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/theme/app_theme.dart';
import 'package:handoff/features/profile/screens/help_screen.dart';
import '../../accessibility.dart';

/// "How Handoff works" explains each step of a handoff (FR-34).
void main() {
  Future<void> pumpHelp(WidgetTester tester, {double textScale = 1, bool dark = false}) async {
    tester.view.physicalSize = const Size(360 * 3, 690 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      home: const HelpScreen(),
    ));
  }

  Future<void> openCard(WidgetTester tester, String title) async {
    final card = find.text(title);
    await tester.scrollUntilVisible(card, 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();
  }

  test('covers every stage of a handoff, in order', () {
    expect(HelpScreen.steps.map((s) => s.title), [
      'Sign in',
      'Add your address',
      'List your items',
      'Browse your building',
      'Ask questions',
      'Send a request',
      'Choose a buyer',
      'Send the advance',
      'Mark it sold',
      'Do the move-in check',
      'Pay and close',
    ]);
    for (final step in HelpScreen.steps) {
      expect(step.summary, isNotEmpty, reason: step.title);
      expect(step.details, isNotEmpty, reason: step.title);
    }
  });

  test('says who does each step', () {
    final roles = {for (final s in HelpScreen.steps) s.title: s.role};
    expect(roles['List your items'], HelpRole.movingOut);
    expect(roles['Choose a buyer'], HelpRole.movingOut);
    expect(roles['Mark it sold'], HelpRole.movingOut);
    expect(roles['Send a request'], HelpRole.movingIn);
    expect(roles['Send the advance'], HelpRole.movingIn);
    expect(roles['Do the move-in check'], HelpRole.movingIn);
    expect(roles['Sign in'], HelpRole.everyone);
  });

  test('promises no alerts, since push alerts are Backlog (FR-30)', () {
    final text = [
      for (final s in HelpScreen.steps) ...[s.title, s.summary, ...s.details],
      for (final t in HelpScreen.topics) ...[t.title, ...t.details],
    ].join(' ').toLowerCase();
    expect(text, isNot(contains('alert')));
    expect(text, isNot(contains('notif')));
    expect(text, isNot(contains('push')));
  });

  testWidgets('lists each step with who does it and a summary', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpHelp(tester);

    expect(find.text('How Handoff works'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Use your Northeastern email. There is no password.'), findsOneWidget);
    // A screen reader reads each card as one item: "Step 1, Sign in, Everyone, …".
    expect(find.bySemanticsLabel(RegExp(r'^Step 1\sSign in\sEveryone\s')), findsOneWidget);

    final last = find.text('Pay and close');
    await tester.scrollUntilVisible(last, 200, scrollable: find.byType(Scrollable).first);
    expect(last, findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Step 11\sPay and close\s')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('opening a step shows its details, and they use the app\'s button names', (tester) async {
    await pumpHelp(tester);
    expect(find.textContaining('Pass on this item'), findsNothing);

    await openCard(tester, 'Send the advance');

    expect(find.textContaining('"Pass on this item"'), findsOneWidget);
    expect(find.textContaining('"Ask to change"'), findsOneWidget);
    expect(find.textContaining('24 hours'), findsOneWidget);
  });

  testWidgets('explains what happens when a deal falls through', (tester) async {
    await pumpHelp(tester);

    await openCard(tester, 'If a deal falls through');

    expect(find.textContaining('Either of you can cancel a deal'), findsOneWidget);

    final money = find.textContaining('Handoff never takes, holds, or refunds money');
    await tester.scrollUntilVisible(money, 200, scrollable: find.byType(Scrollable).first);
    expect(money, findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets('every card opens without layout errors and meets accessibility guidelines at 2x text (${dark ? 'dark' : 'light'})', (tester) async {
      await pumpHelp(tester, textScale: 2, dark: dark);

      final titles = [...HelpScreen.steps.map((s) => s.title), ...HelpScreen.topics.map((t) => t.title)];
      for (final title in titles) {
        await openCard(tester, title);
      }

      expect(tester.takeException(), isNull);
      await expectMeetsAccessibilityGuidelines(tester);
    });
  }
}
