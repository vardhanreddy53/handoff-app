// Model: BrowseSort, BrowseSortField, SortOrder. How Browse orders items (FR-17).
//
// Kept with the models, not in BrowseService as the class diagram shows,
// because User stores the remembered choice and models don't depend on services.

/// Ascending or descending. Shared with the Requests sort (Sprint 3).
enum SortOrder {
  /// Low to high, or oldest first.
  ascending,
  /// High to low, or newest first.
  descending;

  /// The other direction.
  SortOrder get flipped => this == ascending ? descending : ascending;

  /// The order stored as [name]. Anything else reads as ascending.
  static SortOrder fromName(String? name) => name == descending.name ? descending : ascending;
}

/// What Browse can sort by (FR-17), with the words shown for each direction (NFR-7).
enum BrowseSortField {
  /// By price. Free items count as $0.
  price('Price', ascendingLabel: 'Lowest price', descendingLabel: 'Highest price'),
  /// By when the item was listed.
  dateListed('Date listed', ascendingLabel: 'Oldest listed', descendingLabel: 'Newest listed'),
  /// By the seller's move-out time, when the item expires.
  moveOutDate('Move-out date', ascendingLabel: 'Moving out soonest', descendingLabel: 'Moving out latest'),
  /// By the seller's unit number.
  unit('Unit', ascendingLabel: 'Unit, low to high', descendingLabel: 'Unit, high to low');

  const BrowseSortField(this.label, {required this.ascendingLabel, required this.descendingLabel});

  /// The field's name in the sort menu.
  final String label;
  /// The words for low to high, for example "Lowest price".
  final String ascendingLabel;
  /// The words for high to low, for example "Highest price".
  final String descendingLabel;

  /// The direction that's usually wanted first, picked when the field changes.
  SortOrder get naturalOrder => this == dateListed ? SortOrder.descending : SortOrder.ascending;

  /// The field stored as [name], or null if there is none.
  static BrowseSortField? fromName(String? name) {
    for (final f in values) {
      if (f.name == name) return f;
    }
    return null;
  }
}

/// One sort choice: a field and a direction. Stored on User when remembered.
class BrowseSort {
  /// Creates a sort by [field] in [order].
  const BrowseSort(this.field, this.order);

  /// Cheapest first, as on wireframe 05.
  static const BrowseSort standard = BrowseSort(BrowseSortField.price, SortOrder.ascending);

  /// What to sort by.
  final BrowseSortField field;
  /// Low to high, or high to low.
  final SortOrder order;

  /// "Lowest price", "Newest listed", ...
  String get label => order == SortOrder.ascending ? field.ascendingLabel : field.descendingLabel;

  /// The fields stored on the user to remember this choice.
  Map<String, dynamic> toMap() => {'field': field.name, 'order': order.name};

  /// Null when [map] is missing or unreadable, so the default applies.
  static BrowseSort? fromMap(Object? map) {
    if (map is! Map) return null;
    final field = BrowseSortField.fromName(map['field'] as String?);
    if (field == null) return null;
    return BrowseSort(field, SortOrder.fromName(map['order'] as String?));
  }

  @override
  bool operator ==(Object other) => other is BrowseSort && other.field == field && other.order == order;

  @override
  int get hashCode => Object.hash(field, order);

  @override
  String toString() => 'BrowseSort(${field.name}, ${order.name})';
}
