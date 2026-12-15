import '../core/errors/app_exception.dart';
import '../data/models/browse_sort.dart';
import '../data/models/handoff.dart';
import '../data/models/item.dart';
import '../data/models/user.dart';
import '../data/repositories/handoff_repository.dart';
import '../data/repositories/item_repository.dart';
import '../data/repositories/user_repository.dart';

/// What a buyer is looking at on Browse (FR-13, FR-17, FR-41).
class BrowseQuery {
  /// Creates a query for one address. By default it shows every unit, with no keyword, in the standard order.
  const BrowseQuery({
    required this.addressId,
    this.unitId,
    this.keyword = '',
    this.sort = BrowseSort.standard,
  });

  /// The address being browsed.
  final String addressId;

  /// Only this unit, or every unit at the address when null.
  final String? unitId;
  /// Search text matched against the title, category, and description (FR-41). Empty shows everything.
  final String keyword;
  /// How the items are ordered (FR-17).
  final BrowseSort sort;

  /// A copy with the given values changed. [clearUnit] goes back to every unit.
  BrowseQuery copyWith({String? keyword, BrowseSort? sort, String? unitId, bool clearUnit = false}) => BrowseQuery(
        addressId: addressId,
        unitId: clearUnit ? null : (unitId ?? this.unitId),
        keyword: keyword ?? this.keyword,
        sort: sort ?? this.sort,
      );
}

/// One unit filter chip on Browse: "Unit 2 (yours)", "Unit 1".
class BrowseUnit {
  /// Creates a chip for one unit.
  const BrowseUnit({required this.unitId, required this.label, required this.isOwnUnit});

  /// The unit this chip filters on.
  final String unitId;
  /// The unit's name, such as "Unit 2".
  final String label;
  /// True for the unit the user is moving into.
  final bool isOwnUnit;
}

/// Browsing items at the address the user is moving into (US-4).
///
/// Firestore returns every available item at the address; filtering by unit
/// and keyword, hiding expired items, and sorting happen here, on the phone,
/// so no composite indexes are needed and changes are instant.
class BrowseService {
  /// Creates the service with its repositories. [clock] sets the current time in tests.
  BrowseService({
    required this._items,
    required this._handoffs,
    required this._users,
    DateTime Function()? clock,
  }) : _now = clock ?? (() => DateTime.now().toUtc());

  final ItemRepository _items;
  final HandoffRepository _handoffs;
  final UserRepository _users;
  final DateTime Function() _now;

  /// The current time in UTC, from the service's clock.
  DateTime now() => _now();

  /// The user's active moving-in handoffs. Each one is an address they can browse.
  Stream<List<Handoff>> watchMovingIn(String userId) => _handoffs
      .listForUser(userId)
      .map((handoffs) => handoffs.where((h) => !h.isMovingOut && h.isActive).toList());

  /// Every item buyers can see at [addressId], before filtering.
  Stream<List<Item>> watchAvailable(String addressId) => _items.watchAvailable(addressId);

  /// Streams one item as it changes, or null once it is deleted.
  Stream<Item?> watchItem(String itemId) => _items.watchById(itemId);

  /// Name and photo of the person selling an item.
  Future<PublicProfile?> seller(String sellerId) => _users.getPublicProfile(sellerId);

  /// What Browse shows for [query]: available, not expired, not the user's own,
  /// in the chosen unit, matching the keyword, and sorted (FR-13, FR-17, FR-41).
  static List<Item> apply(
    List<Item> items,
    BrowseQuery query, {
    required String userId,
    required DateTime now,
  }) {
    final shown = items.where((item) {
      if (!item.isAvailable() || item.isExpired(now)) return false;
      // You can't buy your own listing, for example when moving out of and into the same building.
      if (item.sellerId == userId) return false;
      if (query.unitId != null && item.unitId != query.unitId) return false;
      return item.matchesKeyword(query.keyword);
    }).toList();
    shown.sort((a, b) => compare(a, b, query.sort));
    return shown;
  }

  /// Orders two items by [sort]. Ties go to the newest listing, so the order is stable.
  static int compare(Item a, Item b, BrowseSort sort) {
    final primary = switch (sort.field) {
      BrowseSortField.price => (a.priceCents ?? 0).compareTo(b.priceCents ?? 0),
      BrowseSortField.dateListed => _listed(a).compareTo(_listed(b)),
      BrowseSortField.moveOutDate => a.expiresAt.compareTo(b.expiresAt),
      BrowseSortField.unit => compareUnitLabels(a.unitLabel, b.unitLabel),
    };
    final directed = sort.order == SortOrder.ascending ? primary : -primary;
    if (directed != 0) return directed;
    return _listed(b).compareTo(_listed(a));
  }

  /// "Unit 2" before "Unit 10": compares the first number, then the text.
  static int compareUnitLabels(String a, String b) {
    final na = int.tryParse(RegExp(r'\d+').stringMatch(a) ?? '');
    final nb = int.tryParse(RegExp(r'\d+').stringMatch(b) ?? '');
    if (na != null && nb != null && na != nb) return na.compareTo(nb);
    if ((na == null) != (nb == null)) return na == null ? 1 : -1;
    return a.toLowerCase().compareTo(b.toLowerCase());
  }

  /// The unit chips: the user's own unit first, then every unit that has items, in order.
  static List<BrowseUnit> unitsFor(List<Item> items, Handoff handoff, {required String userId, required DateTime now}) {
    final labels = <String, String>{};
    for (final item in items) {
      if (item.isAvailable() && !item.isExpired(now) && item.sellerId != userId) {
        labels[item.unitId] = item.unitLabel;
      }
    }
    labels.remove(handoff.unitId);
    final others = labels.entries.toList()..sort((a, b) => compareUnitLabels(a.value, b.value));
    return [
      BrowseUnit(unitId: handoff.unitId, label: handoff.unitLabel, isOwnUnit: true),
      for (final e in others) BrowseUnit(unitId: e.key, label: e.value, isOwnUnit: false),
    ];
  }

  /// One item for the detail page. Throws when it's gone or no longer for sale.
  Future<Item> getItem(String itemId) async {
    final item = await _items.getById(itemId);
    if (item == null || !item.isAvailable()) {
      throw const AppException('This item is no longer available.', kind: AppErrorKind.notFound);
    }
    return item;
  }

  static DateTime _listed(Item item) => item.publishedAt ?? item.createdAt;
}
