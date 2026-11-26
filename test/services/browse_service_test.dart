import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/data/models/browse_sort.dart';
import 'package:handoff/data/models/handoff.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/services/browse_service.dart';
import 'package:mockito/mockito.dart';

import '../features/browse/browse_test_data.dart';
import '../helpers.dart';
import '../mocks.dart';

/// Aug 25: before every test item's move-out (Aug 31).
final DateTime now = DateTime.utc(2026, 8, 25);

List<String> ids(List<Item> items) => [for (final i in items) i.id];

List<Item> run(List<Item> items, {String? unitId, String keyword = '', BrowseSort sort = BrowseSort.standard}) =>
    BrowseService.apply(
      items,
      BrowseQuery(addressId: 'addr', unitId: unitId, keyword: keyword, sort: sort),
      userId: buyerId,
      now: now,
    );

void main() {
  group('apply: what Browse shows (FR-13)', () {
    test('hides drafts, sold, removed, and expired items', () {
      final items = [
        listed('ok'),
        listed('draft', status: ItemStatus.draft),
        listed('sold', status: ItemStatus.sold),
        listed('removed', status: ItemStatus.removed),
        listed('past', moveOutDay: 24),
      ];
      expect(ids(run(items)), ['ok']);
    });

    test("hides the buyer's own listings", () {
      expect(ids(run([listed('mine', sellerId: buyerId), listed('theirs')])), ['theirs']);
    });

    test('filters by unit (FR-13)', () {
      final items = [listed('u2'), listed('u1', unitId: 'addr_1', unitLabel: 'Unit 1')];
      expect(ids(run(items, unitId: 'addr_1')), ['u1']);
      expect(ids(run(items)), unorderedEquals(['u1', 'u2']));
    });

    test('searches title, category, and description (FR-41)', () {
      final items = [
        listed('lamp', title: 'Desk lamp', category: ItemCategory.lighting),
        listed('bed', title: 'Bed frame', category: ItemCategory.bed, description: 'Metal, full size'),
        listed('fan', title: 'Box fan', category: ItemCategory.fan),
      ];
      expect(ids(run(items, keyword: 'LAMP')), ['lamp']);
      expect(ids(run(items, keyword: 'lighting')), ['lamp']);
      expect(ids(run(items, keyword: 'metal')), ['bed']);
      expect(run(items, keyword: 'sofa'), isEmpty);
      expect(run(items, keyword: '  '), hasLength(3));
    });
  });

  group('sorting (FR-17)', () {
    final cheap = listed('cheap', priceCents: 1000, listedDay: 10, moveOutDay: 30, unitId: 'addr_10', unitLabel: 'Unit 10');
    final free = listed('free', free: true, listedDay: 12, moveOutDay: 31, unitId: 'addr_2', unitLabel: 'Unit 2');
    final pricey = listed('pricey', priceCents: 6000, listedDay: 15, moveOutDay: 28, unitId: 'addr_1', unitLabel: 'Unit 1');
    final items = [cheap, free, pricey];

    test('price, free first when lowest', () {
      expect(ids(run(items)), ['free', 'cheap', 'pricey']);
      expect(ids(run(items, sort: const BrowseSort(BrowseSortField.price, SortOrder.descending))),
          ['pricey', 'cheap', 'free']);
    });

    test('date listed', () {
      expect(ids(run(items, sort: const BrowseSort(BrowseSortField.dateListed, SortOrder.descending))),
          ['pricey', 'free', 'cheap']);
    });

    test('move-out date', () {
      expect(ids(run(items, sort: const BrowseSort(BrowseSortField.moveOutDate, SortOrder.ascending))),
          ['pricey', 'cheap', 'free']);
    });

    test('unit, by number so Unit 2 comes before Unit 10', () {
      expect(ids(run(items, sort: const BrowseSort(BrowseSortField.unit, SortOrder.ascending))),
          ['pricey', 'free', 'cheap']);
    });

    test('ties go to the newest listing', () {
      final a = listed('older', priceCents: 1000, listedDay: 10);
      final b = listed('newer', priceCents: 1000, listedDay: 15);
      expect(ids(run([a, b])), ['newer', 'older']);
    });

    test('compareUnitLabels puts numbers before names', () {
      final labels = ['Unit BASEMENT', 'Unit 10', 'Unit 2B', 'Unit 2'];
      labels.sort(BrowseService.compareUnitLabels);
      expect(labels, ['Unit 2', 'Unit 2B', 'Unit 10', 'Unit BASEMENT']);
    });
  });

  test('unitsFor: own unit first, then units with items, in order', () {
    final items = [
      listed('a', unitId: 'addr_10', unitLabel: 'Unit 10'),
      listed('b', unitId: 'addr_1', unitLabel: 'Unit 1'),
      listed('c', unitId: 'addr_3', unitLabel: 'Unit 3', status: ItemStatus.sold),
      listed('d', unitId: 'addr_1', unitLabel: 'Unit 1'),
    ];
    final units = BrowseService.unitsFor(items, buyerHandoff(), userId: buyerId, now: now);
    expect([for (final u in units) u.label], ['Unit 2', 'Unit 1', 'Unit 10']);
    expect(units.first.isOwnUnit, isTrue);
  });

  group('with repositories', () {
    late MockItemRepository items;
    late MockHandoffRepository handoffs;
    late MockUserRepository users;
    late BrowseService service;

    setUp(() {
      items = MockItemRepository();
      handoffs = MockHandoffRepository();
      users = MockUserRepository();
      service = BrowseService(items: items, handoffs: handoffs, users: users, clock: () => now);
    });

    test('watchMovingIn keeps only active moving-in handoffs', () async {
      when(handoffs.listForUser(buyerId)).thenAnswer((_) => Stream.value([
            buyerHandoff(),
            testHandoff(id: 'out', userId: buyerId, role: HandoffRole.movingOut),
          ]));
      final result = await service.watchMovingIn(buyerId).first;
      expect([for (final h in result) h.id], ['in']);
    });

    test('getItem throws when the item is gone or not for sale', () async {
      when(items.getById('sold')).thenAnswer((_) async => listed('sold', status: ItemStatus.sold));
      when(items.getById('gone')).thenAnswer((_) async => null);
      when(items.getById('ok')).thenAnswer((_) async => listed('ok'));

      expect((await service.getItem('ok')).id, 'ok');
      await expectLater(service.getItem('sold'), throwsA(isA<AppException>()));
      await expectLater(service.getItem('gone'), throwsA(isA<AppException>()));
    });
  });
}
