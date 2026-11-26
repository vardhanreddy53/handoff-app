// Model: Unit, UnitSummary, JoinResult (FR-5, FR-6).

import 'address.dart';
import 'handoff.dart';

/// One apartment inside an Address. Roommates moving out of the same apartment
/// share one Unit (FR-6). Stored in `units/{addressId}_{normalizedUnit}`.
class Unit {
  Unit({
    required this.id,
    required this.addressId,
    required this.normalizedUnit,
    required this.displayLabel,
    required this.createdAt,
  });

  /// A new unit for [rawUnit] at [addressId]. The id is built from both, so two
  /// roommates adding "Apt #2" and "2" at the same time still get one Unit.
  factory Unit.create(String addressId, String rawUnit, DateTime now) {
    final normalized = normalize(rawUnit);
    return Unit(
      id: idFor(addressId, normalized),
      addressId: addressId,
      normalizedUnit: normalized,
      displayLabel: labelFor(normalized),
      createdAt: now,
    );
  }

  final String id;
  final String addressId;

  /// "2", "2B", "BASEMENT"
  final String normalizedUnit;

  /// "Unit 2"
  final String displayLabel;
  final DateTime createdAt;

  /// Longest unit we accept after normalizing.
  static const int maxLength = 10;

  /// "APT", "Unit", "No." and similar words, or a "#", at the start. A word only
  /// counts when a space, "#", ".", digit, or the end follows it, so "Apt2" is
  /// stripped but a unit called "Unity" is not.
  static final RegExp _prefix =
      RegExp(r'^(?:(?:APARTMENT|APT|UNIT|SUITE|STE|NUMBER|NO)(?=[\s#.\d]|$)\.?|#)\s*#?\s*');

  /// Maps the many ways a lease writes a unit to one value (FR-5):
  /// "Apt #2", "Unit 2", "#2", "2", and "apt. 02" all become "2"; "Unit 2-b" becomes "2B".
  /// Returns an empty string when nothing is left.
  static String normalize(String rawUnit) {
    var value = rawUnit.trim().toUpperCase();
    while (true) {
      final stripped = value.replaceFirst(_prefix, '').trim();
      if (stripped == value) break;
      value = stripped;
    }
    value = value.replaceAll(RegExp(r'[^A-Z0-9]'), '');
    return value.replaceFirst(RegExp(r'^0+(?=\d)'), '');
  }

  static String idFor(String addressId, String normalizedUnit) => '${addressId}_$normalizedUnit';

  static String labelFor(String normalizedUnit) => 'Unit $normalizedUnit';

  Map<String, dynamic> toMap() => {
        'addressId': addressId,
        'normalizedUnit': normalizedUnit,
        'displayLabel': displayLabel,
        'createdAt': createdAt,
      };

  factory Unit.fromMap(String id, Map<String, dynamic> map) {
    final normalized = map['normalizedUnit'] as String? ?? '';
    return Unit(
      id: id,
      addressId: map['addressId'] as String? ?? '',
      normalizedUnit: normalized,
      displayLabel: map['displayLabel'] as String? ?? labelFor(normalized),
      createdAt: map['createdAt'] as DateTime? ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}

/// One unit at an address, as shown on the address form: label and how many
/// items are available there (wireframe 03).
class UnitSummary {
  const UnitSummary({
    required this.unitId,
    required this.displayLabel,
    required this.availableItemCount,
    required this.isOwnUnit,
  });

  final String unitId;
  final String displayLabel;
  final int availableItemCount;
  final bool isOwnUnit;
}

/// What happened when a user added an address (FR-5): the Address, Unit, and
/// Handoff they ended up with, whether each was new, and every unit at the address.
class JoinResult {
  const JoinResult({
    required this.address,
    required this.unit,
    required this.handoff,
    required this.addressCreated,
    required this.unitCreated,
    required this.unitsAtAddress,
  });

  final Address address;
  final Unit unit;
  final Handoff handoff;
  final bool addressCreated;
  final bool unitCreated;
  final List<UnitSummary> unitsAtAddress;

  /// "Saved as Unit 2"
  String savedAsLabel() => 'Saved as ${unit.displayLabel}';

  int get totalAvailableItems => unitsAtAddress.fold(0, (sum, u) => sum + u.availableItemCount);

  int get unitsWithItems => unitsAtAddress.where((u) => u.availableItemCount > 0).length;
}
