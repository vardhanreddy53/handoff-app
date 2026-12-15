import 'package:uuid/uuid.dart';

import '../core/errors/app_exception.dart';
import '../data/models/address.dart';
import '../data/models/handoff.dart';
import '../data/models/unit.dart';
import '../data/repositories/address_repository.dart';
import '../data/repositories/handoff_repository.dart';
import '../data/repositories/places_gateway.dart';
import '../data/repositories/unit_repository.dart';

/// Adding an address: autocomplete, finding or creating the Address and Unit,
/// and starting the user's Handoff (US-2, FR-3, FR-5, FR-6).
class AddressService {
  /// Creates the service with the Places gateway and its repositories.
  ///
  /// [clock] sets the current time in tests.
  AddressService({
    required this._places,
    required this._addresses,
    required this._units,
    required this._handoffs,
    DateTime Function()? clock,
  }) : _now = clock ?? (() => DateTime.now().toUtc());

  final PlacesGateway _places;
  final AddressRepository _addresses;
  final UnitRepository _units;
  final HandoffRepository _handoffs;
  final DateTime Function() _now;

  /// Fewest characters before autocomplete starts searching.
  static const int minQueryLength = 3;

  /// Groups autocomplete calls into one billed session; reset after each pick.
  String _session = const Uuid().v4();

  /// Street addresses matching [query]. Returns an empty list until the query
  /// has at least [minQueryLength] characters.
  Future<List<AddressPrediction>> autocomplete(String query) async {
    final q = query.trim();
    if (q.length < minQueryLength) return const [];
    return _places.autocomplete(q, _session);
  }

  /// Looks up the full address for a picked prediction and ends the search session.
  Future<AddressSuggestion> resolve(AddressPrediction prediction) async {
    try {
      return await _places.details(prediction.placeId, _session);
    } finally {
      _session = const Uuid().v4();
    }
  }

  /// Shows what [rawUnit] will be saved as, for example "Saved as Unit 2",
  /// or null if it isn't a valid unit yet.
  static String? savedAsPreview(String rawUnit) {
    final normalized = Unit.normalize(rawUnit);
    if (normalized.isEmpty || normalized.length > Unit.maxLength) return null;
    return 'Saved as ${Unit.labelFor(normalized)}';
  }

  /// Adds [userId] to the address and unit, creating either if it doesn't exist
  /// yet, and starts their Handoff (FR-5, FR-6). If they already have an active
  /// Handoff for this unit and role, its move date is updated instead.
  ///
  /// A person moves out of one place and into one place, so a user has at
  /// most one active Handoff per role. Adding a different unit in a role they
  /// already have is refused until they delete that Handoff on Home.
  ///
  /// [moveDate] is a UTC instant: the exact move-out time for moving out, or
  /// noon Boston time on the move-in day for moving in.
  Future<JoinResult> join({
    required String userId,
    required AddressSuggestion suggestion,
    required String rawUnit,
    required HandoffRole role,
    required DateTime moveDate,
  }) async {
    final normalizedUnit = Unit.normalize(rawUnit);
    if (normalizedUnit.isEmpty) {
      throw const AppException('Enter your apartment or unit, like Apt 2.', kind: AppErrorKind.validation);
    }
    if (normalizedUnit.length > Unit.maxLength) {
      throw const AppException('That unit is too long. Use the number on your lease, like 2B.',
          kind: AppErrorKind.validation);
    }
    final now = _now();
    if (role == HandoffRole.movingOut && !moveDate.isAfter(now)) {
      throw const AppException('Pick a move-out time in the future.', kind: AppErrorKind.validation);
    }
    if (role == HandoffRole.movingIn && moveDate.isBefore(now.subtract(const Duration(days: 1)))) {
      throw const AppException('Pick a move-in date that is today or later.', kind: AppErrorKind.validation);
    }

    final newAddress = Address.fromSuggestion(suggestion, now);
    // Checked before joining, so a refused address isn't joined at all.
    final current = await _handoffs.findActiveForRole(userId, role);
    if (current != null && current.unitId != Unit.idFor(newAddress.id, normalizedUnit)) {
      throw _alreadyHave(current);
    }

    final (address: address, created: addressCreated) = await _addresses.getOrCreate(newAddress);
    // Join before reading units: security rules only show units to members (NFR-3).
    await _addresses.addMember(address.id, userId);
    final (unit: unit, created: unitCreated) = await _units.getOrCreate(Unit.create(address.id, rawUnit, now));

    if (current != null && current.unitId != unit.id) throw _alreadyHave(current);
    var handoff = current;
    if (handoff != null) {
      handoff.changeMoveDate(moveDate);
      await _handoffs.update(handoff);
    } else {
      handoff = Handoff(
        id: '',
        userId: userId,
        addressId: address.id,
        unitId: unit.id,
        role: role,
        moveDate: moveDate.toUtc(),
        addressLabel: address.street,
        unitLabel: unit.displayLabel,
        createdAt: now,
      );
      final id = await _handoffs.create(handoff);
      handoff = Handoff.fromMap(id, handoff.toMap());
    }

    return JoinResult(
      address: address,
      unit: unit,
      handoff: handoff,
      addressCreated: addressCreated,
      unitCreated: unitCreated,
      unitsAtAddress: await unitsAtAddress(address.id, ownUnitId: unit.id),
    );
  }

  /// Every unit at the address with its available item count: the user's own
  /// unit first, then the others in order (wireframe 03).
  Future<List<UnitSummary>> unitsAtAddress(String addressId, {required String ownUnitId}) async {
    final units = await _units.listForAddress(addressId);
    final counts = await _units.availableItemCounts(addressId);
    final summaries = [
      for (final u in units)
        UnitSummary(
          unitId: u.id,
          displayLabel: u.displayLabel,
          availableItemCount: counts[u.id] ?? 0,
          isOwnUnit: u.id == ownUnitId,
        ),
    ]..sort((a, b) {
        if (a.isOwnUnit != b.isOwnUnit) return a.isOwnUnit ? -1 : 1;
        return _compareUnits(a.displayLabel, b.displayLabel);
      });
    return summaries;
  }

  static AppException _alreadyHave(Handoff current) {
    final place = '${current.addressLabel}, ${current.unitLabel}';
    return AppException(
      current.isMovingOut
          ? "You're already moving out of $place. Delete that move on Home to add a different one."
          : "You're already moving into $place. Delete that move on Home to add a different one.",
      kind: AppErrorKind.validation,
    );
  }

  /// The user's active handoffs, soonest move first (FR-3). Home shows these.
  Stream<List<Handoff>> watchHandoffs(String userId) => _handoffs.listForUser(userId);

  /// Closes a handoff, for example when the user added the wrong address.
  Future<void> leave(String handoffId) async {
    final handoff = await _handoffs.getById(handoffId);
    if (handoff == null) return;
    handoff.close(_now());
    await _handoffs.update(handoff);
  }

  /// "Unit 2" before "Unit 10": compares the leading number, then the rest.
  static int _compareUnits(String a, String b) {
    final na = int.tryParse(RegExp(r'\d+').stringMatch(a) ?? '');
    final nb = int.tryParse(RegExp(r'\d+').stringMatch(b) ?? '');
    if (na != null && nb != null && na != nb) return na.compareTo(nb);
    if ((na == null) != (nb == null)) return na == null ? 1 : -1;
    return a.compareTo(b);
  }
}
