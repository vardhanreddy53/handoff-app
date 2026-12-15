import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/core/theme/app_theme.dart';
import 'package:handoff/data/models/handoff.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/features/browse/controllers/browse_controller.dart';
import 'package:handoff/features/browse/controllers/building_map_controller.dart';
import 'package:handoff/features/browse/screens/browse_screen.dart';
import 'package:handoff/services/maps_service.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';

import '../../mocks.dart';
import '../../services/maps_service_test.dart' show missionHill;
import 'browse_test_data.dart';
import '../../accessibility.dart';

/// Arjun is moving into Unit 2; Unit 1 has a lamp, Unit 2 a desk and a bed frame.
List<Item> building() => [
      listed('desk', title: 'Desk'),
      listed('bed', title: 'Bed frame', priceCents: 4000),
      listed('lamp', title: 'Desk lamp', free: true, unitId: 'addr_1', unitLabel: 'Unit 1'),
    ];

void main() {
  late MockBrowseService browse;
  late MockMapsService maps;

  setUp(() {
    browse = MockBrowseService();
    maps = MockMapsService();
    when(browse.now()).thenReturn(DateTime.utc(2026, 8, 25));
    when(browse.watchMovingIn(buyerId)).thenAnswer((_) => Stream.value([buyerHandoff()]));
    when(browse.watchAvailable(any)).thenAnswer((_) => Stream.value(building()));
    when(maps.address('addr')).thenAnswer((_) async => missionHill());
  });

  group('BrowseController map state (FR-40)', () {
    test('counts items per unit for the whole building, own unit first, ignoring filters', () async {
      final c = BrowseController(browse, MockProfileService(), userId: buyerId);
      await pumpEventQueue();
      c
        ..search('lamp')
        ..filterUnit('addr_1');

      expect([for (final u in c.unitCounts) '${u.unit.label}: ${u.count}'], ['Unit 2: 2', 'Unit 1: 1']);
      c.dispose();
    });

    test('switches to the map, and a unit on the map opens the list for that unit', () async {
      final c = BrowseController(browse, MockProfileService(), userId: buyerId);
      await pumpEventQueue();
      c.setShowMap(true);
      expect(c.showMap, isTrue);

      c.showUnitInList('addr_1');
      expect(c.showMap, isFalse);
      expect([for (final i in c.items) i.id], ['lamp']);
      c.dispose();
    });
  });

  group('BuildingMapController', () {
    test('loads the building and its distance to campus', () async {
      final c = BuildingMapController(maps, addressId: 'addr');
      expect(c.loading, isTrue);
      await pumpEventQueue();
      expect(c.address?.street, '242 Mission Hill Ave');
      expect(c.hasLocation, isTrue);
      expect(c.distanceMiles, closeTo(1.07, 0.05));
      c.dispose();
    });

    test('a missing building or a failed load says so, and retry recovers', () async {
      when(maps.address('gone')).thenAnswer((_) async => null);
      final missing = BuildingMapController(maps, addressId: 'gone');
      await pumpEventQueue();
      expect(missing.error?.kind, AppErrorKind.notFound);

      var fail = true;
      when(maps.address('flaky')).thenAnswer((_) async {
        if (fail) throw Exception('offline');
        return missionHill();
      });
      final flaky = BuildingMapController(maps, addressId: 'flaky');
      await pumpEventQueue();
      expect(flaky.error?.kind, AppErrorKind.network);
      fail = false;
      flaky.retry();
      await pumpEventQueue();
      expect(flaky.error, isNull);
      expect(flaky.address, isNotNull);

      missing.dispose();
      flaky.dispose();
    });

    test('directions report why they could not open', () async {
      when(maps.openDirections(any)).thenThrow(const AppException("We couldn't open your maps app."));
      final c = BuildingMapController(maps, addressId: 'addr');
      await pumpEventQueue();
      expect(await c.openDirections(), "We couldn't open your maps app.");
      c.dispose();
    });
  });

  group('Browse map view (FR-40)', () {
    Future<void> pump(WidgetTester tester, {bool dark = false, double scale = 1}) async {
      tester.view.physicalSize = const Size(360 * 3, 690 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final router = GoRouter(routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => ChangeNotifierProvider(
            create: (_) => BrowseController(browse, MockProfileService(), userId: buyerId),
            child: const BrowseScreen(),
          ),
        ),
      ]);
      await tester.pumpWidget(Provider<MapsService>.value(
        value: maps,
        child: MaterialApp.router(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          routerConfig: router,
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Map'));
      await tester.pumpAndSettle();
    }

    testWidgets('shows the building, the distance, directions, and items per unit', (tester) async {
      await pump(tester);

      // No Maps key in tests, so the place for the map shows the address.
      expect(find.text('242 Mission Hill Ave, Boston, MA 02120'), findsOneWidget);
      expect(find.text("1.1 miles from Northeastern's Boston campus"), findsOneWidget);
      expect(find.text('Directions'), findsOneWidget);
      expect(find.text('Unit 2 (yours)'), findsOneWidget);
      expect(find.text('2 items'), findsOneWidget);
      expect(find.text('Unit 1'), findsOneWidget);
      expect(find.text('1 item'), findsOneWidget);
      expect(find.byType(TextField), findsNothing, reason: 'search belongs to the list');
    });

    testWidgets('a unit opens the list with only its items', (tester) async {
      await pump(tester);
      await tester.ensureVisible(find.text('Unit 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unit 1'));
      await tester.pumpAndSettle();

      expect(find.text('Desk lamp'), findsOneWidget);
      expect(find.text('Bed frame'), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('Directions opens the maps app, or says why not', (tester) async {
      await pump(tester);
      await tester.ensureVisible(find.text('Directions'));
      await tester.tap(find.text('Directions'));
      await tester.pumpAndSettle();
      verify(maps.openDirections(any)).called(1);

      when(maps.openDirections(any)).thenThrow(const AppException("We couldn't open your maps app."));
      await tester.tap(find.text('Directions'));
      await tester.pumpAndSettle();
      expect(find.text("We couldn't open your maps app."), findsOneWidget);
    });

    testWidgets('List goes back to the items', (tester) async {
      await pump(tester);
      await tester.tap(find.text('List'));
      await tester.pumpAndSettle();
      expect(find.text('Desk lamp'), findsOneWidget);
    });

    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('renders and meets accessibility guidelines (${dark ? 'dark' : 'light'}, ${scale}x text) without layout errors (NFR-6)',
            (tester) async {
          await pump(tester, dark: dark, scale: scale);
          expect(tester.takeException(), isNull);
          await expectMeetsAccessibilityGuidelines(tester);
        });
      }
    }
  });

  test('a user moving in nowhere has no units to count', () async {
    when(browse.watchMovingIn(buyerId)).thenAnswer((_) => Stream.value(const <Handoff>[]));
    final c = BrowseController(browse, MockProfileService(), userId: buyerId);
    await pumpEventQueue();
    expect(c.unitCounts, isEmpty);
    c.dispose();
  });
}
