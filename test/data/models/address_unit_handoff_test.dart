import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/data/models/address.dart';
import 'package:handoff/data/models/handoff.dart';
import 'package:handoff/data/models/unit.dart';

import '../../helpers.dart';

void main() {
  group('Unit.normalize (FR-5)', () {
    const cases = {
      'Apt #2': '2',
      'Unit 2': '2',
      '#2': '2',
      '2': '2',
      '# 4': '4',
      'apt. 02': '2',
      'APT2': '2',
      'Unit 2-b': '2B',
      'Apartment 3F': '3F',
      'Apt No. 5': '5',
      'Suite 100': '100',
      'basement': 'BASEMENT',
      'Unity': 'UNITY',
      '0': '0',
      'Apt': '',
      '   ': '',
    };
    cases.forEach((raw, expected) {
      test('"$raw" -> "$expected"', () => expect(Unit.normalize(raw), expected));
    });

    test('create builds the id and label from the address and normalized unit', () {
      final unit = Unit.create('242-mission-hill-ave-02120', 'Apt #2', testNow);
      expect(unit.id, '242-mission-hill-ave-02120_2');
      expect(unit.normalizedUnit, '2');
      expect(unit.displayLabel, 'Unit 2');
    });

    test('round-trips through a map', () {
      final unit = Unit.create('a', '2B', testNow);
      final copy = Unit.fromMap(unit.id, unit.toMap());
      expect([copy.id, copy.addressId, copy.normalizedUnit, copy.displayLabel], [unit.id, 'a', '2B', 'Unit 2B']);
    });
  });

  group('Address.normalize (FR-5)', () {
    test('street suffixes and directions are shortened, so spellings match', () {
      expect(Address.normalize(testSuggestion(street: '242 Mission Hill Avenue')), '242-mission-hill-ave-02120');
      expect(Address.normalize(testSuggestion(street: '242 Mission Hill Ave.')), '242-mission-hill-ave-02120');
      expect(Address.normalize(testSuggestion(street: '10 West Street')), '10-w-st-02120');
    });

    test('uses the 5-digit ZIP, or the city when there is no ZIP', () {
      expect(Address.normalize(testSuggestion(zip: '02120-3456')), '242-mission-hill-ave-02120');
      expect(Address.normalize(testSuggestion(zip: '', city: 'Jamaica Plain')), '242-mission-hill-ave-jamaica-plain');
    });

    test('the key never contains "_", which unit ids use as a separator', () {
      expect(Address.normalize(testSuggestion(street: '5_6 Odd St')), isNot(contains('_')));
    });

    test('fromSuggestion uses the key as the id and round-trips', () {
      final address = Address.fromSuggestion(testSuggestion(), testNow);
      expect(address.id, address.normalizedKey);
      final copy = Address.fromMap(address.id, address.toMap());
      expect([copy.street, copy.zip, copy.latitude, copy.longitude], ['242 Mission Hill Ave', '02120', 42.33, -71.1]);
    });
  });

  group('Handoff', () {
    Handoff handoff() => Handoff(
          id: 'h1',
          userId: 'u1',
          addressId: 'a',
          unitId: 'a_2',
          role: HandoffRole.movingOut,
          moveDate: DateTime.utc(2026, 8, 31, 22),
          addressLabel: '242 Mission Hill Ave',
          unitLabel: 'Unit 2',
          createdAt: testNow,
        );

    test('round-trips through a map', () {
      final copy = Handoff.fromMap('h1', handoff().toMap());
      expect(copy.role, HandoffRole.movingOut);
      expect(copy.moveDate, DateTime.utc(2026, 8, 31, 22));
      expect(copy.unitLabel, 'Unit 2');
      expect(copy.status, HandoffStatus.active);
    });

    test('route params map to roles', () {
      expect(HandoffRole.fromRouteParam('moving-in'), HandoffRole.movingIn);
      expect(HandoffRole.fromRouteParam('moving-out'), HandoffRole.movingOut);
      expect(HandoffRole.fromRouteParam(null), HandoffRole.movingOut);
      expect(HandoffRole.movingIn.routeParam, 'moving-in');
    });

    test('daysUntilMove counts Boston days', () {
      expect(handoff().daysUntilMove(testNow), 11);
    });

    test('close marks it closed', () {
      final h = handoff()..close(testNow);
      expect(h.status, HandoffStatus.closed);
      expect(h.closedAt, testNow);
      expect(h.isActive, isFalse);
    });
  });
}
