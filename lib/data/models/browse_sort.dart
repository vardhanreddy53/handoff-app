// Model: BrowseSort, BrowseSortField, SortOrder. How Browse orders items (FR-17).
//
// Kept with the models, not in BrowseService as the class diagram shows,
// because User stores the remembered choice and models don't depend on services.

/// Ascending or descending. Shared with the Requests sort (Sprint 3).
enum SortOrder {
  ascending,
  descending;

  SortOrder get flipped => this == ascending ? descending : ascending;

  static SortOrder fromName(String? name) => name == descending.name ? descending : ascending;
}

/// What Browse can sort by (FR-17), with the words shown for each direction (NFR-7).
enum BrowseSortField {
  price('Price', ascendingLabel: 'Lowest price', descendingLabel: 'Highest price'),
  dateListed('Date listed', ascendingLabel: 'Oldest listed', descendingLabel: 'Newest listed'),
  moveOutDate('Move-out date', ascendingLabel: 'Moving out soonest', descendingLabel: 'Moving out latest'),
  unit('Unit', ascendingLabel: 'Unit, low to high', descendingLabel: 'Unit, high to low');

  const BrowseSortField(this.label, {required this.ascendingLabel, required this.descendingLabel});

  final String label;
  final String ascendingLabel;
  final String descendingLabel;

  /// The direction that's usually wanted first, picked when the field changes.
  SortOrder get naturalOrder => this == dateListed ? SortOrder.descending : SortOrder.ascending;

  static BrowseSortField? fromName(String? name) {
    for (final f in values) {
      if (f.name == name) return f;
    }
    return null;
  }
}

/// One sort choice: a field and a direction. Stored on User when remembered.
class BrowseSort {
  const BrowseSort(this.field, this.order);

  /// Cheapest first, as on wireframe 05.
  static const BrowseSort standard = BrowseSort(BrowseSortField.price, SortOrder.ascending);

  final BrowseSortField field;
  final SortOrder order;

  /// "Lowest price", "Newest listed", ...
  String get label => order == SortOrder.ascending ? field.ascendingLabel : field.descendingLabel;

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
