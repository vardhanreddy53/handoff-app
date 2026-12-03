import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/data/models/address.dart';
import 'package:handoff/data/models/handoff.dart';
import 'package:handoff/data/models/unit.dart';
import 'package:handoff/services/address_service.dart';
import 'package:mockito/mockito.dart';

import '../helpers.dart';
import '../mocks.dart';

void main() {
  late MockPlacesGateway places;
  late MockAddressRepository addresses;
  late MockUnitRepository units;
  late MockHandoffRepository handoffs;
  late AddressService service;

  const addressId = '242-mission-hill-ave-02120';
  final moveOut = DateTime.utc(2026, 8, 31, 22);

  void stubJoin({bool addressExists = false, bool unitExists = false, Handoff? existingHandoff}) {
    when(addresses.getOrCreate(any)).thenAnswer(
      (inv) async => (address: inv.positionalArguments.first as Address, created: !addressExists),
    );
    when(units.getOrCreate(any)).thenAnswer(
      (inv) async => (unit: inv.positionalArguments.first as Unit, created: !unitExists),
    );
    when(handoffs.findActiveForRole(any, any)).thenAnswer((_) async => existingHandoff);
    when(handoffs.create(any)).thenAnswer((_) async => 'h1');
    when(units.listForAddress(addressId)).thenAnswer(
      (_) async => [
        Unit.create(addressId, '2', testNow),
        Unit.create(addressId, '1', testNow),
        Unit.create(addressId, '3', testNow),
      ],
    );
    when(units.availableItemCounts(addressId))
        .thenAnswer((_) async => {'${addressId}_1': 3, '${addressId}_2': 5, '${addressId}_3': 2});
  }

  setUp(() {
    places = MockPlacesGateway();
    addresses = MockAddressRepository();
    units = MockUnitRepository();
    handoffs = MockHandoffRepository();
    service = AddressService(
      places: places,
      addresses: addresses,
      units: units,
      handoffs: handoffs,
      clock: () => testNow,
    );
  });

  group('join', () {
    test('creates the address, joins it, creates the unit and handoff (FR-5)', () async {
      stubJoin();

      final result = await service.join(
        userId: 'u1',
        suggestion: testSuggestion(),
        rawUnit: 'Apt #2',
        role: HandoffRole.movingOut,
        moveDate: moveOut,
      );

      verifyInOrder([
        addresses.getOrCreate(any),
        addresses.addMember(addressId, 'u1'),
        units.getOrCreate(any),
      ]);
      final saved = verify(handoffs.create(captureAny)).captured.single as Handoff;
      expect(saved.userId, 'u1');
      expect(saved.unitId, '${addressId}_2');
      expect(saved.role, HandoffRole.movingOut);
      expect(saved.moveDate, moveOut);
      expect(saved.addressLabel, '242 Mission Hill Ave');
      expect(saved.unitLabel, 'Unit 2');

      expect(result.handoff.id, 'h1');
      expect(result.addressCreated, isTrue);
      expect(result.savedAsLabel(), 'Saved as Unit 2');
    });

    test('reports existing address and unit, and lists units with your unit first', () async {
      stubJoin(addressExists: true, unitExists: true);

      final result = await service.join(
        userId: 'u2',
        suggestion: testSuggestion(),
        rawUnit: '2',
        role: HandoffRole.movingIn,
        moveDate: DateTime.utc(2026, 9, 1, 16),
      );

      expect(result.addressCreated, isFalse);
      expect(result.unitCreated, isFalse);
      expect(result.unitsAtAddress.map((u) => u.displayLabel), ['Unit 2', 'Unit 1', 'Unit 3']);
      expect(result.unitsAtAddress.first.isOwnUnit, isTrue);
      expect(result.totalAvailableItems, 10);
      expect(result.unitsWithItems, 3);
    });

    test('updates the move date instead of creating a second handoff', () async {
      final existing = Handoff(
        id: 'h0',
        userId: 'u1',
        addressId: addressId,
        unitId: '${addressId}_2',
        role: HandoffRole.movingOut,
        moveDate: DateTime.utc(2026, 8, 30, 16),
        createdAt: testNow,
      );
      stubJoin(addressExists: true, unitExists: true, existingHandoff: existing);

      final result = await service.join(
        userId: 'u1',
        suggestion: testSuggestion(),
        rawUnit: 'Unit 2',
        role: HandoffRole.movingOut,
        moveDate: moveOut,
      );

      verifyNever(handoffs.create(any));
      final updated = verify(handoffs.update(captureAny)).captured.single as Handoff;
      expect(updated.id, 'h0');
      expect(updated.moveDate, moveOut);
      expect(result.handoff.id, 'h0');
    });

    group('one move-out and one move-in at a time', () {
      Handoff current(HandoffRole role, {String street = '75-peterborough-st-02215', String unit = '5'}) => Handoff(
            id: 'h0',
            userId: 'u1',
            addressId: street,
            unitId: '${street}_$unit',
            role: role,
            moveDate: DateTime.utc(2026, 8, 30, 16),
            createdAt: testNow,
            addressLabel: '75 Peterborough St',
            unitLabel: 'Unit $unit',
          );

      test('refuses a second move-out before joining the new address', () async {
        stubJoin(existingHandoff: current(HandoffRole.movingOut));

        await expectLater(
          service.join(
            userId: 'u1',
            suggestion: testSuggestion(),
            rawUnit: '2',
            role: HandoffRole.movingOut,
            moveDate: moveOut,
          ),
          throwsA(isA<AppException>()
              .having((e) => e.kind, 'kind', AppErrorKind.validation)
              .having((e) => e.message, 'message',
                  "You're already moving out of 75 Peterborough St, Unit 5. Delete that move on Home to add a different one.")),
        );
        verify(handoffs.findActiveForRole('u1', HandoffRole.movingOut));
        verifyNever(addresses.getOrCreate(any));
        verifyNever(addresses.addMember(any, any));
        verifyNever(handoffs.create(any));
      });

      test('refuses a second move-in, even in another unit of the same building', () async {
        stubJoin(existingHandoff: current(HandoffRole.movingIn, street: addressId, unit: '3'));

        await expectLater(
          service.join(
            userId: 'u1',
            suggestion: testSuggestion(),
            rawUnit: '2',
            role: HandoffRole.movingIn,
            moveDate: moveOut,
          ),
          throwsA(isA<AppException>().having((e) => e.message, 'message', startsWith("You're already moving into"))),
        );
        verifyNever(handoffs.create(any));
      });

      test('a move-out does not block a move-in', () async {
        stubJoin();
        when(handoffs.findActiveForRole('u1', HandoffRole.movingIn)).thenAnswer((_) async => null);

        final result = await service.join(
          userId: 'u1',
          suggestion: testSuggestion(),
          rawUnit: '2',
          role: HandoffRole.movingIn,
          moveDate: moveOut,
        );

        verify(handoffs.findActiveForRole('u1', HandoffRole.movingIn));
        expect(result.handoff.role, HandoffRole.movingIn);
        verify(handoffs.create(any));
      });
    });

    final invalid = <String, ({String unit, HandoffRole role, DateTime date})>{
      'an empty unit': (unit: 'Apt #', role: HandoffRole.movingOut, date: moveOut),
      'a unit longer than 10 characters': (unit: 'ABCDEFGHIJK', role: HandoffRole.movingOut, date: moveOut),
      'a move-out time in the past': (unit: '2', role: HandoffRole.movingOut, date: testNow),
      'a move-in date before today': (
        unit: '2',
        role: HandoffRole.movingIn,
        date: testNow.subtract(const Duration(days: 2)),
      ),
    };
    invalid.forEach((name, input) {
      test('rejects $name without saving anything', () async {
        await expectLater(
          service.join(
            userId: 'u1',
            suggestion: testSuggestion(),
            rawUnit: input.unit,
            role: input.role,
            moveDate: input.date,
          ),
          throwsA(isA<AppException>().having((e) => e.kind, 'kind', AppErrorKind.validation)),
        );
        verifyNever(addresses.getOrCreate(any));
        verifyNever(handoffs.create(any));
      });
    });
  });

  test('unitsAtAddress sorts numbers numerically, then letters', () async {
    when(units.listForAddress('a')).thenAnswer(
      (_) async => [for (final u in ['B', '10', '2', '1A']) Unit.create('a', u, testNow)],
    );
    when(units.availableItemCounts('a')).thenAnswer((_) async => {});

    final summaries = await service.unitsAtAddress('a', ownUnitId: 'a_10');

    expect(summaries.map((u) => u.displayLabel), ['Unit 10', 'Unit 1A', 'Unit 2', 'Unit B']);
    expect(summaries.every((u) => u.availableItemCount == 0), isTrue);
  });

  group('autocomplete', () {
    test('waits for at least 3 characters', () async {
      expect(await service.autocomplete('24'), isEmpty);
      verifyNever(places.autocomplete(any, any));
    });

    test('uses one session per search and starts a new one after a pick', () async {
      const prediction = AddressPrediction(placeId: 'p1', mainText: '242 Mission Hill Ave');
      when(places.autocomplete(any, any)).thenAnswer((_) async => [prediction]);
      when(places.details(any, any)).thenAnswer((_) async => testSuggestion());

      await service.autocomplete('242 Mis');
      await service.autocomplete('242 Missi');
      await service.resolve(prediction);
      await service.autocomplete('75 Pet');

      final sessions = verify(places.autocomplete(any, captureAny)).captured;
      final detailSession = verify(places.details('p1', captureAny)).captured.single;
      expect(sessions[0], sessions[1]);
      expect(detailSession, sessions[0]);
      expect(sessions[2], isNot(sessions[0]));
    });
  });

  test('savedAsPreview', () {
    expect(AddressService.savedAsPreview('Apt #2'), 'Saved as Unit 2');
    expect(AddressService.savedAsPreview('Apt'), isNull);
    expect(AddressService.savedAsPreview('ABCDEFGHIJK'), isNull);
  });

  test('leave closes the handoff', () async {
    when(handoffs.getById('h1')).thenAnswer(
      (_) async => Handoff(
        id: 'h1',
        userId: 'u1',
        addressId: 'a',
        unitId: 'a_2',
        role: HandoffRole.movingIn,
        moveDate: moveOut,
        createdAt: testNow,
      ),
    );

    await service.leave('h1');

    final saved = verify(handoffs.update(captureAny)).captured.single as Handoff;
    expect(saved.status, HandoffStatus.closed);
    expect(saved.closedAt, testNow);
  });
}
