import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/core/theme/app_theme.dart';
import 'package:handoff/data/models/balance_payment.dart';
import 'package:handoff/data/models/deal.dart';
import 'package:handoff/data/models/user.dart';
import 'package:handoff/features/advance/controllers/advance_controller.dart';
import 'package:handoff/features/advance/screens/confirm_advance_screen.dart';
import 'package:handoff/features/advance/screens/send_advance_screen.dart';
import 'package:handoff/features/auth/controllers/auth_controller.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';

import '../../helpers.dart';
import '../../mocks.dart';
import '../../accessibility.dart';

/// Maya asked Arjun for a $10 advance.
Deal tenDollars({DealStatus status = DealStatus.awaitingConfirmation}) => testDeal(advanceCents: 1000, status: status);

/// Arjun says the $10 is sent with Venmo.
Deal sent() => tenDollars()..markAdvanceSent(PaymentMethod.venmo, testNow.add(const Duration(hours: 1)));

Finder moneyField() => find.byWidgetPredicate((w) => w is TextField && w.decoration?.prefixText == r'$ ');

void main() {
  late MockDealService deals;

  setUp(() {
    deals = MockDealService();
    when(deals.now()).thenReturn(testNow.add(const Duration(hours: 1)));
  });

  AdvanceController controllerFor(Deal deal, {String userId = 'u2'}) {
    when(deals.watchDeal('deal1')).thenAnswer((_) => Stream.value(deal));
    final c = AdvanceController(deals, dealId: 'deal1', userId: userId);
    addTearDown(c.dispose);
    return c;
  }

  /// The screen on top of a plain "Deal page", so popping has somewhere to go.
  Future<void> pump(WidgetTester tester, AdvanceController c, Widget screen, {bool dark = false, double scale = 1}) async {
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
    addTearDown(() => unawaited(users.close()));
    users.add(testUser(id: c.userId)..timeZone = 'Asia/Kolkata');
    await tester.pump();

    final router = GoRouter(initialLocation: '/deal/step', routes: [
      GoRoute(
        path: '/deal',
        builder: (_, _) => const Text('Deal page'),
        routes: [
          GoRoute(
            path: 'step',
            builder: (_, _) => MultiProvider(
              providers: [
                ChangeNotifierProvider.value(value: auth),
                ChangeNotifierProvider.value(value: c),
              ],
              child: screen,
            ),
          ),
        ],
      ),
      GoRoute(path: '/my-items', builder: (_, state) => Text('My items ${state.uri.queryParameters['tab']}')),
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

  group('AdvanceController', () {
    test('the buyer picks how they paid, then marks it sent', () async {
      final c = controllerFor(tenDollars());
      await pumpEventQueue();
      expect([c.isBuyer, c.canMarkSent, c.canChangeAmount, c.method], [true, true, true, null]);

      expect(await c.markSent(), isFalse, reason: 'no method yet');
      c.chooseMethod(PaymentMethod.zelle);
      expect(await c.markSent(), isTrue);
      verify(deals.markAdvanceSent(any, buyerId: 'u2', method: PaymentMethod.zelle)).called(1);
    });

    test('after "Not received" the last method is picked and sending again is allowed', () async {
      final c = controllerFor(sent()..advanceNotReceived(testNow));
      await pumpEventQueue();
      expect([c.method, c.canMarkSent, c.canChangeAmount], [PaymentMethod.venmo, true, false]);
    });

    test('every step goes through the service, and errors are shown', () async {
      final c = controllerFor(tenDollars(), userId: 'u1');
      await pumpEventQueue();
      expect(c.isSeller, isTrue);
      expect(c.canMarkSent, isFalse);

      await c.updateAdvance(500);
      verify(deals.updateAdvance(any, sellerId: 'u1', amountCents: 500)).called(1);
      await c.keepAdvance();
      verify(deals.declineAdvanceChange(any, sellerId: 'u1')).called(1);
      await c.confirmReceived();
      verify(deals.confirmAdvance(any, sellerId: 'u1')).called(1);
      await c.notReceived();
      verify(deals.markAdvanceNotReceived(any, sellerId: 'u1')).called(1);
      await c.requestChange(500, 'note');
      verify(deals.requestAdvanceChange(any, buyerId: 'u1', amountCents: 500, note: 'note')).called(1);
      await c.pass();
      verify(deals.pass(any, buyerId: 'u1')).called(1);

      when(deals.confirmAdvance(any, sellerId: anyNamed('sellerId')))
          .thenThrow(const AppException('There is no advance to confirm right now.', kind: AppErrorKind.validation));
      expect(await c.confirmReceived(), isFalse);
      expect(c.error?.message, 'There is no advance to confirm right now.');
    });

    test('a missing deal is reported', () async {
      when(deals.watchDeal('deal1')).thenAnswer((_) => Stream.value(null));
      final c = AdvanceController(deals, dealId: 'deal1', userId: 'u2');
      addTearDown(c.dispose);
      await pumpEventQueue();
      expect(c.error?.kind, AppErrorKind.notFound);
      expect(await c.pass(), isFalse);
    });
  });

  group('Send an advance (wireframe 08)', () {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('renders and meets accessibility guidelines (${dark ? 'dark' : 'light'}, ${scale}x text)', (tester) async {
          await pump(tester, controllerFor(tenDollars()), const SendAdvanceScreen(), dark: dark, scale: scale);
          expect(tester.takeException(), isNull);
          await expectMeetsAccessibilityGuidelines(tester);
        });
      }
    }

    testWidgets('shows the deal, then pick Venmo and mark it sent', (tester) async {
      await pump(tester, controllerFor(tenDollars()), const SendAdvanceScreen());

      expect(find.text(r'Maya accepted your $40 request'), findsOneWidget);
      expect(find.textContaining('Confirm by Aug 21, 10:00 AM Boston (7:30 PM your time)'), findsOneWidget);
      await tester.scrollUntilVisible(find.text(r'$30'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text(r'$30'), findsOneWidget, reason: 'balance at move-in');
      expect(find.text('Pick how you paid'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Venmo'), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Venmo'));
      await tester.pump();
      await tester.tap(find.text(r"I've sent $10"));
      await tester.pumpAndSettle();

      verify(deals.markAdvanceSent(any, buyerId: 'u2', method: PaymentMethod.venmo)).called(1);
      expect(find.text('Deal page'), findsOneWidget, reason: 'goes back to the deal');
    });

    testWidgets('ask to change the amount', (tester) async {
      await pump(tester, controllerFor(tenDollars()), const SendAdvanceScreen());

      await tester.scrollUntilVisible(find.text('Ask to change'), 200, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ask to change'));
      await tester.pumpAndSettle();
      await tester.enterText(moneyField(), '5');
      await tester.pump();
      await tester.tap(find.text(r'Ask for $5'));
      await tester.pumpAndSettle();

      verify(deals.requestAdvanceChange(any, buyerId: 'u2', amountCents: 500, note: null)).called(1);
    });

    testWidgets('a pending change request is shown instead of the link', (tester) async {
      final deal = tenDollars()..advance.requestChange(500, null);
      await pump(tester, controllerFor(deal), const SendAdvanceScreen());
      await tester.scrollUntilVisible(
        find.text(r'You asked for $5 instead. Waiting for Maya.'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Ask to change'), findsNothing);
    });

    testWidgets("after 'Not received' the buyer sends it again", (tester) async {
      await pump(tester, controllerFor(sent()..advanceNotReceived(testNow)), const SendAdvanceScreen());
      expect(find.text("Maya didn't get the advance"), findsOneWidget);
      expect(find.text('Pass on this item'), findsNothing);
      await tester.tap(find.text(r"I've sent $10 again"));
      await tester.pumpAndSettle();
      verify(deals.markAdvanceSent(any, buyerId: 'u2', method: PaymentMethod.venmo)).called(1);
    });

    testWidgets('pass asks first', (tester) async {
      await pump(tester, controllerFor(tenDollars()), const SendAdvanceScreen());
      await tester.tap(find.text('Pass on this item'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pass'));
      await tester.pumpAndSettle();
      verify(deals.pass(any, buyerId: 'u2')).called(1);
      expect(find.text('My items buying'), findsOneWidget);
    });
  });

  group("The seller's advance page (FR-21)", () {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('renders and meets accessibility guidelines (${dark ? 'dark' : 'light'}, ${scale}x text)', (tester) async {
          await pump(tester, controllerFor(sent(), userId: 'u1'), const ConfirmAdvanceScreen(), dark: dark, scale: scale);
          expect(tester.takeException(), isNull);
          await expectMeetsAccessibilityGuidelines(tester);
        });
      }
    }

    testWidgets("asks if Arjun's advance arrived; confirm marks it sold", (tester) async {
      await pump(tester, controllerFor(sent(), userId: 'u1'), const ConfirmAdvanceScreen());
      expect(find.text("Did you get Arjun's advance?"), findsOneWidget);
      expect(find.textContaining(r'Arjun says they sent $10 with Venmo on Aug 20'), findsOneWidget);

      await tester.tap(find.text('Yes, I got it'));
      await tester.pumpAndSettle();
      verify(deals.confirmAdvance(any, sellerId: 'u1')).called(1);
      expect(find.text('Sold to Arjun.'), findsOneWidget);
    });

    testWidgets('not received asks first', (tester) async {
      await pump(tester, controllerFor(sent(), userId: 'u1'), const ConfirmAdvanceScreen());
      await tester.tap(find.text('Not received'));
      await tester.pumpAndSettle();
      expect(find.text("Didn't get it?"), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Not received').last);
      await tester.pumpAndSettle();
      verify(deals.markAdvanceNotReceived(any, sellerId: 'u1')).called(1);
    });

    testWidgets("answer the buyer's change request: change it or keep it", (tester) async {
      final deal = tenDollars()..advance.requestChange(500, 'Short on cash');
      await pump(tester, controllerFor(deal, userId: 'u1'), const ConfirmAdvanceScreen());
      expect(find.text('Arjun asked for a different advance'), findsOneWidget);
      expect(find.text(r'Arjun asks for $5 instead of $10: "Short on cash"'), findsOneWidget);

      await tester.tap(find.text(r'Change to $5'));
      await tester.pumpAndSettle();
      verify(deals.updateAdvance(any, sellerId: 'u1', amountCents: 500)).called(1);
      await tester.tap(find.text(r'Keep $10'));
      await tester.pumpAndSettle();
      verify(deals.declineAdvanceChange(any, sellerId: 'u1')).called(1);
    });

    testWidgets('the seller can change the advance before it is sent', (tester) async {
      await pump(tester, controllerFor(tenDollars(), userId: 'u1'), const ConfirmAdvanceScreen());
      await tester.tap(find.text('Change the advance'));
      await tester.pumpAndSettle();
      await tester.enterText(moneyField(), '0');
      await tester.pump();
      await tester.tap(find.text(r'Ask for $0'));
      await tester.pumpAndSettle();
      verify(deals.updateAdvance(any, sellerId: 'u1', amountCents: 0)).called(1);
    });

    testWidgets('a sold deal has nothing left to do', (tester) async {
      await pump(tester, controllerFor(sent()..confirmAdvance(testNow), userId: 'u1'), const ConfirmAdvanceScreen());
      expect(find.text('Sold to Arjun'), findsOneWidget);
      expect(find.text('Yes, I got it'), findsNothing);
    });
  });
}
