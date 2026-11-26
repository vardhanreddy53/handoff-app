import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/data/models/browse_sort.dart';
import 'package:handoff/data/models/handoff.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/features/browse/controllers/browse_controller.dart';
import 'package:mockito/mockito.dart';

import '../../helpers.dart';
import '../../mocks.dart';
import 'browse_test_data.dart';

void main() {
  late MockBrowseService browse;
  late MockProfileService profiles;
  late StreamController<List<Handoff>> handoffs;
  late StreamController<List<Item>> items;

  setUp(() {
    browse = MockBrowseService();
    profiles = MockProfileService();
    handoffs = StreamController<List<Handoff>>.broadcast();
    items = StreamController<List<Item>>.broadcast();
    when(browse.now()).thenReturn(DateTime.utc(2026, 8, 25));
    when(browse.watchMovingIn(buyerId)).thenAnswer((_) => handoffs.stream);
    when(browse.watchAvailable(any)).thenAnswer((_) => items.stream);
    when(profiles.saveBrowseSort(any, any)).thenAnswer((_) async => testUser());
  });

  tearDown(() async {
    await handoffs.close();
    await items.close();
  });

  Future<BrowseController> ready({BrowseSort? saved, List<Item>? list}) async {
    final c = BrowseController(browse, profiles, userId: buyerId, savedSort: saved);
    handoffs.add([buyerHandoff()]);
    await pumpEventQueue();
    items.add(list ??
        [
          listed('desk', title: 'Desk', priceCents: 3000),
          listed('lamp', title: 'Desk lamp', free: true, unitId: 'addr_1', unitLabel: 'Unit 1'),
          listed('ac', title: 'Window AC unit', priceCents: 6000, category: ItemCategory.airConditioner),
        ]);
    await pumpEventQueue();
    return c;
  }

  test('loads the moving-in address, then its items, cheapest first', () async {
    final c = BrowseController(browse, profiles, userId: buyerId);
    expect(c.loading, isTrue);
    handoffs.add([buyerHandoff()]);
    await pumpEventQueue();
    verify(browse.watchAvailable('addr'));
    items.add([listed('a', priceCents: 5000), listed('b', priceCents: 1000)]);
    await pumpEventQueue();

    expect(c.loading, isFalse);
    expect([for (final i in c.items) i.id], ['b', 'a']);
    c.dispose();
  });

  test('asks for an address when the user is not moving in anywhere', () async {
    final c = BrowseController(browse, profiles, userId: buyerId);
    handoffs.add(const []);
    await pumpEventQueue();
    expect(c.needsAddress, isTrue);
    expect(c.items, isEmpty);
    c.dispose();
  });

  test('search and unit filter narrow the list; units list own unit first', () async {
    final c = await ready();
    expect([for (final u in c.units) u.label], ['Unit 2', 'Unit 1']);

    c.search('lamp');
    expect([for (final i in c.items) i.id], ['lamp']);

    c.search('');
    c.filterUnit('addr_2');
    expect([for (final i in c.items) i.id], ['desk', 'ac']);
    expect(c.isOwnUnit(c.items.first), isTrue);
    c.dispose();
  });

  test('uses the remembered sort', () async {
    final c = await ready(saved: const BrowseSort(BrowseSortField.price, SortOrder.descending));
    expect(c.rememberSort, isTrue);
    expect([for (final i in c.items) i.id], ['ac', 'desk', 'lamp']);
    c.dispose();
  });

  test('remembering a sort saves it; turning remember off clears it (FR-17)', () async {
    final c = await ready();
    const newest = BrowseSort(BrowseSortField.dateListed, SortOrder.descending);

    await c.changeSort(newest, remember: false);
    verifyNever(profiles.saveBrowseSort(any, any));
    expect(c.sort, newest);

    await c.changeSort(newest, remember: true);
    verify(profiles.saveBrowseSort(buyerId, newest)).called(1);

    await c.changeSort(newest, remember: false);
    verify(profiles.saveBrowseSort(buyerId, null)).called(1);
    c.dispose();
  });

  test('a failed save still applies the sort', () async {
    when(profiles.saveBrowseSort(any, any)).thenThrow(Exception('offline'));
    final c = await ready();
    const highest = BrowseSort(BrowseSortField.price, SortOrder.descending);
    await c.changeSort(highest, remember: true);
    expect(c.sort, highest);
    c.dispose();
  });

  test('switching address listens to the new building', () async {
    final c = await ready();
    final other = buyerHandoff(id: 'in2', addressId: 'addr2', unitId: 'addr2_7', unitLabel: 'Unit 7');
    handoffs.add([buyerHandoff(), other]);
    await pumpEventQueue();
    c.filterUnit('addr_1');

    c.selectHandoff(other);
    expect(c.handoff?.id, 'in2');
    expect(c.unitId, isNull);
    verify(browse.watchAvailable('addr2'));
    c.dispose();
  });

  test('shows an error and recovers on retry (NFR-10)', () async {
    final c = BrowseController(browse, profiles, userId: buyerId);
    handoffs.addError(Exception('offline'));
    await pumpEventQueue();
    expect(c.error, isNotNull);

    c.retry();
    handoffs.add([buyerHandoff()]);
    await pumpEventQueue();
    items.add([listed('a')]);
    await pumpEventQueue();
    expect(c.error, isNull);
    expect(c.items, hasLength(1));
    c.dispose();
  });
}
