// Model: Unit, UnitSummary, JoinResult (FR-5, FR-6).

import 'address.dart';
import 'handoff.dart';

/// One apartment inside an Address. Roommates moving out of the same apartment
/// share one Unit (FR-6). Stored in `units/{addressId}_{normalizedUnit}`.
class Unit {
  /// Creates a unit.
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

  /// The document id: `{addressId}_{normalizedUnit}`.
  final String id;
  /// The building this unit is in.
  final String addressId;

  /// "2", "2B", "BASEMENT"
  final String normalizedUnit;

  /// "Unit 2"
  final String displayLabel;
  /// When the first person added this unit, in UTC.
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

  /// The unit id for [normalizedUnit] at [addressId].
  static String idFor(String addressId, String normalizedUnit) => '${addressId}_$normalizedUnit';

  /// The label people see, for example "Unit 2".
  static String labelFor(String normalizedUnit) => 'Unit $normalizedUnit';

  /// The Firestore fields for this unit.
  Map<String, dynamic> toMap() => {
        'addressId': addressId,
        'normalizedUnit': normalizedUnit,
        'displayLabel': displayLabel,
        'createdAt': createdAt,
      };

  /// Reads a unit stored under [id].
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
  /// Creates a summary of one unit.
  const UnitSummary({
    required this.unitId,
    required this.displayLabel,
    required this.availableItemCount,
    required this.isOwnUnit,
  });

  /// The unit's document id.
  final String unitId;
  /// The label shown, for example "Unit 2".
  final String displayLabel;
  /// How many items are available in this unit.
  final int availableItemCount;
  /// This is the user's own unit.
  final bool isOwnUnit;
}

/// What happened when a user added an address (FR-5): the Address, Unit, and
/// Handoff they ended up with, whether each was new, and every unit at the address.
class JoinResult {
  /// Creates the result of adding an address.
  const JoinResult({
    required this.address,
    required this.unit,
    required this.handoff,
    required this.addressCreated,
    required this.unitCreated,
    required this.unitsAtAddress,
  });

  /// The building the user joined.
  final Address address;
  /// The unit the user joined.
  final Unit unit;
  /// The user's handoff for this unit.
  final Handoff handoff;
  /// This user was the first to add the building.
  final bool addressCreated;
  /// This user was the first to add the unit.
  final bool unitCreated;
  /// Every unit at the building, the user's own first.
  final List<UnitSummary> unitsAtAddress;

  /// "Saved as Unit 2"
  String savedAsLabel() => 'Saved as ${unit.displayLabel}';

  /// How many items are available in the whole building.
  int get totalAvailableItems => unitsAtAddress.fold(0, (sum, u) => sum + u.availableItemCount);

  /// How many units have at least one item available.
  int get unitsWithItems => unitsAtAddress.where((u) => u.availableItemCount > 0).length;
}
