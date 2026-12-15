import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/core/theme/app_theme.dart';
import 'package:handoff/data/models/balance_payment.dart';
import 'package:handoff/data/models/move_in_check.dart';
import 'package:handoff/data/repositories/photo_picker.dart';
import 'package:handoff/features/move_in/controllers/balance_controller.dart';
import 'package:handoff/features/move_in/controllers/move_in_controller.dart';
import 'package:handoff/features/move_in/screens/confirm_balance_screen.dart';
import 'package:handoff/features/move_in/screens/move_in_check_screen.dart';
import 'package:handoff/features/move_in/screens/pay_balance_screen.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';

import '../../helpers.dart';
import '../../mocks.dart';
import '../../accessibility.dart';

final later = testNow.add(const Duration(days: 12));

/// Maya's balance from Arjun's check: the desk missing, so $30 of $55.
BalancePayment mayaOwed({PaymentStatus? status, bool allMissing = false}) {
  final check = testCheck();
  check.entryFor('deal1')!
    ..present = !allMissing
    ..matchesPhotos = allMissing ? null : true;
  check.entryFor('deal2')!.present = false;
  check.confirm(later);
  final p = BalancePayment.fromCheck(check, check.balancesBySeller().single, buyerName: 'Arjun R.', now: later);
  if (status != null) p.status = status;
  return p;
}

void main() {
  late MockMoveInService service;
  late MockPaymentService payments;
  late MockPhotoPicker picker;

  setUp(() {
    service = MockMoveInService();
    payments = MockPaymentService();
    picker = MockPhotoPicker();
  });

  /// [screen] with [controller] at phone size, starting at [location] with the next steps routed.
  Future<void> pump<T extends ChangeNotifier>(
    WidgetTester tester,
    T controller,
    Widget screen, {
    bool dark = false,
    double scale = 1,
  }) async {
    tester.view.physicalSize = const Size(360 * 3, 690 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final router = GoRouter(initialLocation: '/my-items/move-in/h-u2', routes: [
      GoRoute(
        path: '/my-items/move-in/:id',
        builder: (_, _) => ChangeNotifierProvider<T>.value(value: controller, child: screen),
        routes: [GoRoute(path: 'pay', builder: (_, state) => Text('Pay ${state.pathParameters['id']}'))],
      ),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      routerConfig: router,
    ));
    await tester.pumpAndSettle();
  }

  MoveInController checking({MoveInCheck? check}) {
    when(service.start(buyerId: 'u2', buyerHandoffId: 'h-u2')).thenAnswer((_) async => check ?? testCheck());
    final c = MoveInController(service, picker,
        buyerHandoffId: 'h-u2', buyerId: 'u2', buyerName: 'Arjun R.', noteDelay: const Duration(milliseconds: 5));
    addTearDown(c.dispose);
    return c;
  }

  group('MoveInController (FR-26)', () {
    test('starts the check, saves each answer, and saves notes after a pause', () async {
      final c = checking();
      expect(c.loading, isTrue);
      await pumpEventQueue();
      expect([c.loading, c.total, c.answered, c.canConfirm], [false, 2, 0, false]);

      c.setPresent('deal1', true);
      c.setMatches('deal1', false);
      verify(service.saveProgress(any, buyerId: 'u2')).called(2);

      c.setNote('deal1', 'Scratched');
      c.setNote('deal1', 'Scratched top');
      verifyNever(service.saveProgress(any, buyerId: 'u2'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      verify(service.saveProgress(any, buyerId: 'u2')).called(1);

      c.setPresent('deal2', false);
      expect([c.answered, c.canConfirm], [2, true]);
      c.setPresent('deal1', false);
      expect(c.check!.entryFor('deal1')!.matchesPhotos, isNull, reason: 'missing clears the photo answer');
    });

    test('confirm passes the buyer name and keeps the balances', () async {
      when(service.confirm(any, buyerId: anyNamed('buyerId'), buyerName: anyNamed('buyerName')))
          .thenAnswer((_) async => [mayaOwed()]);
      final c = checking();
      await pumpEventQueue();
      c
        ..setPresent('deal1', false)
        ..setPresent('deal2', false);

      expect(await c.confirm(), isTrue);
      verify(service.confirm(any, buyerId: 'u2', buyerName: 'Arjun R.')).called(1);
      expect(c.payments.single.amountCents, 3000);
    });

    test('adds a photo from the camera', () async {
      when(picker.pick(any, limit: anyNamed('limit'))).thenAnswer((_) async => [testLocalPhoto()]);
      when(service.addPhoto(any, any, any, buyerId: anyNamed('buyerId'))).thenAnswer((inv) async => inv.positionalArguments.first as MoveInCheck);
      final c = checking();
      await pumpEventQueue();
      await c.addPhoto('deal1', PhotoSource.camera);
      verify(service.addPhoto(any, 'deal1', any, buyerId: 'u2')).called(1);
    });

    test('a failed save keeps the answers and says so; a failed start is shown', () async {
      when(service.saveProgress(any, buyerId: anyNamed('buyerId'))).thenThrow(Exception('offline'));
      final c = checking();
      await pumpEventQueue();
      c.setPresent('deal1', false);
      await pumpEventQueue();
      expect(c.check!.entryFor('deal1')!.present, isFalse);
      expect(c.error?.canRetry, isTrue);

      when(service.start(buyerId: 'u2', buyerHandoffId: 'h-u2'))
          .thenThrow(const AppException('Nothing to check yet.', kind: AppErrorKind.validation));
      final failed = MoveInController(service, picker, buyerHandoffId: 'h-u2', buyerId: 'u2', buyerName: 'A');
      addTearDown(failed.dispose);
      await pumpEventQueue();
      expect([failed.check, failed.error?.message], [null, 'Nothing to check yet.']);
    });
  });

  group('Move-in check screen (FR-26)', () {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('renders and meets accessibility guidelines (${dark ? 'dark' : 'light'}, ${scale}x text)', (tester) async {
          final c = checking();
          await pump(tester, c, const MoveInCheckScreen(), dark: dark, scale: scale);
          c.setPresent('deal1', true);
          c.setMatches('deal1', false);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await expectMeetsAccessibilityGuidelines(tester);
        });
      }
    }

    testWidgets('answer each item, review the new balance, and confirm', (tester) async {
      when(service.confirm(any, buyerId: anyNamed('buyerId'), buyerName: anyNamed('buyerName')))
          .thenAnswer((_) async => [mayaOwed()]);
      final c = checking();
      await pump(tester, c, const MoveInCheckScreen());

      expect(find.text('FROM MAYA C., YOUR UNIT'), findsOneWidget);
      expect(find.text('0 of 2 checked'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Check every item to continue')).onPressed, isNull);

      await tester.ensureVisible(find.text('Here').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Here').first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Matches photos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Matches photos'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Missing').last, 100, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.text('Missing').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Missing').last);
      await tester.pumpAndSettle();
      expect(c.answered, 2);

      await tester.tap(find.text('Review and confirm'));
      await tester.pumpAndSettle();
      expect(find.text('Confirm your move-in?'), findsOneWidget);
      expect(find.text(r'You owe $30, not $55'), findsOneWidget);
      expect(find.text('Desk is missing, so it is taken off.'), findsOneWidget);

      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      verify(service.confirm(any, buyerId: 'u2', buyerName: 'Arjun R.')).called(1);
      expect(find.text('Pay h-u2'), findsOneWidget);
    });

    testWidgets("a mismatch asks what's different", (tester) async {
      await pump(tester, checking(), const MoveInCheckScreen());
      await tester.ensureVisible(find.text('Here').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Here').first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text("Doesn't match").first);
      await tester.pumpAndSettle();
      await tester.tap(find.text("Doesn't match").first);
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, "What's different?"), 'Slat is cracked');
      await tester.pump();
      expect(find.text('The seller is told. The balance stays the same.'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 10));
      verify(service.saveProgress(any, buyerId: 'u2')).called(3);
    });

    testWidgets('a confirmed check goes on to paying', (tester) async {
      final done = testCheck();
      for (final e in done.entries) {
        e.present = false;
      }
      done.confirm(later);
      await pump(tester, checking(check: done), const MoveInCheckScreen());
      await tester.tap(find.text('Pay balances'));
      await tester.pumpAndSettle();
      expect(find.text('Pay h-u2'), findsOneWidget);
    });
  });

  group('Paying the balance (FR-28)', () {
    BalanceController paying(List<BalancePayment> list) {
      when(payments.watchForBuyerHandoff('u2', 'h-u2')).thenAnswer((_) => Stream.value(list));
      final c = BalanceController(payments, buyerId: 'u2', buyerHandoffId: 'h-u2');
      addTearDown(c.dispose);
      return c;
    }

    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('renders and meets accessibility guidelines (${dark ? 'dark' : 'light'}, ${scale}x text)', (tester) async {
          await pump(tester, paying([mayaOwed()]), const PayBalanceScreen(), dark: dark, scale: scale);
          expect(tester.takeException(), isNull);
          await expectMeetsAccessibilityGuidelines(tester);
        });
      }
    }

    testWidgets('pick how you paid, then mark it paid', (tester) async {
      final c = paying([mayaOwed()]);
      await pump(tester, c, const PayBalanceScreen());

      expect(find.text('Still to pay'), findsOneWidget);
      expect(find.text(r'$30'), findsNWidgets(2), reason: 'the total and the card');
      expect(find.text('Missing, taken off: Desk'), findsOneWidget);

      await tester.tap(find.text('Venmo'));
      await tester.pump();
      await tester.tap(find.text(r"I've paid $30"));
      await tester.pumpAndSettle();
      verify(payments.markPaid(any, buyerId: 'u2', method: PaymentMethod.venmo)).called(1);
    });

    testWidgets('waiting, settled, and complete', (tester) async {
      final c = paying([mayaOwed(status: PaymentStatus.markedPaid)..method = PaymentMethod.zelle]);
      await pump(tester, c, const PayBalanceScreen());
      expect(find.text('You paid with Zelle. Waiting for Maya to confirm.'), findsOneWidget);
      expect(c.allSettled, isFalse);

      final done = paying([mayaOwed(status: PaymentStatus.confirmed), mayaOwed(allMissing: true)]);
      await pump(tester, done, const PayBalanceScreen());
      expect(find.text('Your handoff is complete. You can find it in History.'), findsOneWidget);
      expect(find.text('Nothing to pay.'), findsOneWidget);
      expect(done.dueCents, 0);
    });
  });

  group("Seller confirms the balance (FR-28)", () {
    ConfirmBalanceController owed(BalancePayment p) {
      when(payments.watchPayment('h-u2_u1')).thenAnswer((_) => Stream.value(p));
      final c = ConfirmBalanceController(payments, paymentId: 'h-u2_u1', sellerId: 'u1');
      addTearDown(c.dispose);
      return c;
    }

    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('renders and meets accessibility guidelines (${dark ? 'dark' : 'light'}, ${scale}x text)', (tester) async {
          await pump(tester, owed(mayaOwed(status: PaymentStatus.markedPaid)), const ConfirmBalanceScreen(),
              dark: dark, scale: scale);
          expect(tester.takeException(), isNull);
          await expectMeetsAccessibilityGuidelines(tester);
        });
      }
    }

    testWidgets("shows what was missing and confirms Arjun's payment", (tester) async {
      await pump(tester, owed(mayaOwed(status: PaymentStatus.markedPaid)..method = PaymentMethod.cash), const ConfirmBalanceScreen());

      expect(find.text(r"Did you get Arjun's $30?"), findsOneWidget);
      expect(find.text('Missing. Taken off the balance.'), findsOneWidget);
      await tester.tap(find.text('Yes, I got it'));
      await tester.pumpAndSettle();
      verify(payments.confirmReceived(any, sellerId: 'u1')).called(1);
    });

    testWidgets('nothing to confirm before the buyer pays', (tester) async {
      await pump(tester, owed(mayaOwed()), const ConfirmBalanceScreen());
      expect(find.text(r'Arjun owes you $30'), findsOneWidget);
      expect(find.text('Yes, I got it'), findsNothing);
    });
  });
}
