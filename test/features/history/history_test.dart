import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/core/theme/app_theme.dart';
import 'package:handoff/data/models/balance_payment.dart';
import 'package:handoff/data/models/deal.dart';
import 'package:handoff/data/models/handoff.dart';
import 'package:handoff/data/models/history_entry.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/repositories/history_repository.dart';
import 'package:handoff/features/profile/controllers/history_controller.dart';
import 'package:handoff/features/profile/screens/history_screen.dart';
import 'package:handoff/services/history_service.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';

import '../../helpers.dart';
import '../../mocks.dart';
import '../../accessibility.dart';

final sep1 = DateTime.utc(2026, 9, 1, 16);
final may31 = DateTime.utc(2026, 5, 31, 22);

Handoff past(String id, HandoffRole role, DateTime moveDate, String address, String unit) =>
    Handoff.fromMap(id, {
      ...testHandoff(id: id, role: role, moveDate: moveDate).toMap(),
      'status': 'completed',
      'addressLabel': address,
      'unitLabel': unit,
    });

Deal deal(String id, Map<String, Object?> over) => Deal.fromMap(id, {
      ...testDeal(id: id).toMap(),
      'buyerId': 'u1',
      'buyerHandoffId': 'h-in',
      'status': 'completed',
      'soldAt': sep1,
      'completedAt': sep1,
      ...over,
    });

/// Wireframe 15: moving in Sep 2026 (bed, desk missing, free lamp, a cancelled
/// rug, a passed chair) and moving out in May 2026 (sofa sold, bookshelf expired).
HistorySource source() => HistorySource(
      handoffs: [
        past('h-out', HandoffRole.movingOut, may31, '15 Parker Hill Ave', 'Unit 4'),
        past('h-in', HandoffRole.movingIn, sep1, '242 Mission Hill Ave', 'Unit 2'),
      ],
      boughtDeals: [
        deal('bed', {'itemTitle': 'Bed frame'}),
        deal('desk', {'itemTitle': 'Desk', 'agreedPriceCents': 2500}),
        deal('lamp', {
          'itemTitle': 'Desk lamp', 'agreedPriceCents': 0, 'sellerName': 'Leo M.', 'isSameUnit': false,
          'sellerUnitLabel': 'Unit 1', 'completedAt': DateTime.utc(2026, 8, 31, 16),
        }),
        deal('rug', {'itemTitle': 'Rug', 'status': 'cancelled', 'completedAt': null, 'endedAt': sep1}),
        deal('chair', {'itemTitle': 'Chair', 'status': 'passed', 'soldAt': null}),
        deal('other', {'itemTitle': 'Elsewhere', 'buyerHandoffId': 'h-other'}),
      ],
      soldDeals: [
        deal('d-sofa', {'itemTitle': 'Sofa', 'sellerId': 'u1', 'buyerName': 'Priya S.', 'agreedPriceCents': 6000,
            'completedAt': DateTime.utc(2026, 5, 30, 16)}),
      ],
      listedItems: [
        Item.fromMap('sofa', {...testItem(id: 'sofa', published: true).toMap(), 'title': 'Sofa', 'sellerHandoffId': 'h-out',
            'status': 'completed', 'dealId': 'd-sofa'}),
        Item.fromMap('shelf', {...testItem(id: 'shelf', published: true).toMap(), 'title': 'Bookshelf',
            'sellerHandoffId': 'h-out', 'status': 'expired', 'priceCents': 1500, 'expiresAt': may31}),
        Item.fromMap('gone', {...testItem(id: 'gone', published: true).toMap(), 'sellerHandoffId': 'h-out', 'status': 'removed'}),
      ],
      payments: [
        BalancePayment.fromMap({
          'buyerHandoffId': 'h-in', 'sellerId': 'u1',
          'lines': [{'dealId': 'desk', 'missing': true}],
        }),
      ],
    );

void main() {
  group('HistoryService.build (FR-39)', () {
    test('past handoffs, newest move first, with what happened to each item', () {
      final [moveIn, moveOut] = HistoryService.build(source());

      expect(moveIn.handoff.id, 'h-in');
      expect(moveIn.entries.map((e) => '${e.itemTitle}:${e.ending.name}'),
          ['Desk lamp:completed', 'Bed frame:completed', 'Desk:missing', 'Rug:cancelled']);
      final lamp = moveIn.entries.first;
      expect([lamp.outcome, lamp.otherPerson, lamp.unitLabel, lamp.isSameUnit, lamp.amountCents],
          [HistoryOutcome.bought, 'Leo M.', 'Unit 1', false, 0]);

      expect(moveOut.entries.map((e) => '${e.itemTitle}:${e.outcome.name}:${e.amountCents}'),
          ['Sofa:sold:6000', 'Bookshelf:expired:1500']);
      expect(moveOut.entries.first.otherPerson, 'Priya S.');
      expect(moveOut.entries.last.date, may31);
    });

    test('the totals count only finished items', () {
      final s = HistorySummary.of(HistoryService.build(source()));
      expect([s.bought, s.paidCents, s.sold, s.receivedCents, s.expired], [2, 4000, 1, 6000, 1]);
    });

    test('listPastHandoffs loads, then builds', () async {
      final repo = MockHistoryRepository();
      when(repo.load('u1')).thenAnswer((_) async => source());
      expect(await HistoryService(history: repo).listPastHandoffs('u1'), hasLength(2));
    });
  });

  group('HistoryController', () {
    test('filters bought and sold, and keeps every handoff on All', () async {
      final service = MockHistoryService();
      when(service.listPastHandoffs('u1')).thenAnswer((_) async => HistoryService.build(source()));
      final c = HistoryController(service, userId: 'u1');
      addTearDown(c.dispose);
      await pumpEventQueue();

      expect([c.loading, c.isEmpty, c.visible.length], [false, false, 2]);
      c.setFilter(HistoryFilter.bought);
      expect(c.visible.map((p) => p.handoff.id), ['h-in']);
      c.setFilter(HistoryFilter.sold);
      expect(c.visible.single.entries.map((e) => e.itemTitle), ['Sofa', 'Bookshelf']);
    });

    test('an error can be retried', () async {
      final service = MockHistoryService();
      when(service.listPastHandoffs('u1')).thenThrow(Exception('offline'));
      final c = HistoryController(service, userId: 'u1');
      addTearDown(c.dispose);
      await pumpEventQueue();
      expect(c.error?.kind, AppErrorKind.network);

      when(service.listPastHandoffs('u1')).thenAnswer((_) async => const []);
      await c.load();
      expect([c.error, c.isEmpty], [null, true]);
    });
  });

  group('History screen (wireframe 15)', () {
    Future<HistoryController> pump(WidgetTester tester, List<PastHandoff> past, {bool dark = false, double scale = 1}) async {
      tester.view.physicalSize = const Size(360 * 3, 690 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final service = MockHistoryService();
      when(service.listPastHandoffs('u1')).thenAnswer((_) async => past);
      final c = HistoryController(service, userId: 'u1');
      addTearDown(c.dispose);
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: c,
        child: MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          home: const HistoryScreen(),
        ),
      ));
      await tester.pumpAndSettle();
      return c;
    }

    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('renders and meets accessibility guidelines (${dark ? 'dark' : 'light'}, ${scale}x text)', (tester) async {
          await pump(tester, HistoryService.build(source()), dark: dark, scale: scale);
          expect(tester.takeException(), isNull);
          await expectMeetsAccessibilityGuidelines(tester);
        });
      }
    }

    testWidgets('totals, groups by move, and each item with how it ended', (tester) async {
      await pump(tester, HistoryService.build(source()));

      expect(find.text('2 bought'), findsOneWidget);
      expect(find.text(r'$40 paid'), findsOneWidget);
      expect(find.text(r'$60 received'), findsOneWidget);
      expect(find.text('SEP 2026 · MOVING IN · 242 MISSION HILL AVE, UNIT 2'), findsOneWidget);
      expect(find.text('From Leo M., Unit 1 · Aug 31'), findsOneWidget);
      expect(find.text('Free'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Missing at move-in'), 100, scrollable: find.byType(Scrollable).first);
      expect(find.text('From Maya C. · Sep 1'), findsWidgets);

      await tester.tap(find.text('Sold'));
      await tester.pumpAndSettle();
      expect(find.text('MAY 2026 · MOVING OUT · 15 PARKER HILL AVE, UNIT 4'), findsOneWidget);
      expect(find.text('To Priya S. · May 30'), findsOneWidget);
      expect(find.text('Unsold at move-out · May 31'), findsOneWidget);
      expect(find.text('Expired'), findsOneWidget);
    });

    testWidgets('nothing yet', (tester) async {
      await pump(tester, const []);
      expect(find.textContaining('No past handoffs yet.'), findsOneWidget);
    });
  });
}
