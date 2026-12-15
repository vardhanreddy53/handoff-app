// Model: RequestSort, RequestSortField. How the seller orders an item's requests (FR-17).
//
// Kept with the models next to BrowseSort, because User stores the remembered choice.

import 'browse_sort.dart';
import 'request.dart';

/// What the Requests list can sort by (FR-17), with the words for each direction (NFR-7).
enum RequestSortField {
  /// By the current price.
  amount('Amount', ascendingLabel: 'Lowest offer', descendingLabel: 'Highest offer'),
  /// By when the request was sent.
  newest('Date sent', ascendingLabel: 'Oldest first', descendingLabel: 'Newest first'),
  /// By the buyer's unit number.
  unit('Unit', ascendingLabel: 'Unit, low to high', descendingLabel: 'Unit, high to low');

  const RequestSortField(this.label, {required this.ascendingLabel, required this.descendingLabel});

  /// The field's name in the sort menu.
  final String label;
  /// The words for low to high, for example "Lowest offer".
  final String ascendingLabel;
  /// The words for high to low, for example "Highest offer".
  final String descendingLabel;

  /// Highest offer and newest first are what a seller usually wants first.
  SortOrder get naturalOrder => this == unit ? SortOrder.ascending : SortOrder.descending;

  /// The field stored as [name], or null if there is none.
  static RequestSortField? fromName(String? name) {
    for (final f in values) {
      if (f.name == name) return f;
    }
    return null;
  }
}

/// How the seller orders an item's requests: a field and a direction (FR-17).
class RequestSort {
  /// Creates a sort by [field] in [order].
  const RequestSort(this.field, this.order);

  /// "Highest offer", as on wireframe 07.
  static const RequestSort standard = RequestSort(RequestSortField.amount, SortOrder.descending);

  /// What to sort by.
  final RequestSortField field;
  /// Low to high, or high to low.
  final SortOrder order;

  /// The words for this choice, for example "Highest offer".
  String get label => order == SortOrder.ascending ? field.ascendingLabel : field.descendingLabel;

  /// A sorted copy. Ties go to whoever asked first.
  List<Request> apply(Iterable<Request> requests) {
    int byField(Request a, Request b) => switch (field) {
          RequestSortField.amount => a.currentAmountCents().compareTo(b.currentAmountCents()),
          RequestSortField.newest => a.createdAt.compareTo(b.createdAt),
          RequestSortField.unit => compareUnits(a.buyerUnitLabel, b.buyerUnitLabel),
        };
    return requests.toList()
      ..sort((a, b) {
        final c = order == SortOrder.ascending ? byField(a, b) : byField(b, a);
        return c != 0 ? c : a.createdAt.compareTo(b.createdAt);
      });
  }

  /// "Unit 2" before "Unit 10", then letters.
  static int compareUnits(String a, String b) {
    final na = int.tryParse(RegExp(r'\d+').firstMatch(a)?.group(0) ?? '');
    final nb = int.tryParse(RegExp(r'\d+').firstMatch(b)?.group(0) ?? '');
    if (na != null && nb != null && na != nb) return na.compareTo(nb);
    if (na != null && nb == null) return -1;
    if (na == null && nb != null) return 1;
    return a.compareTo(b);
  }

  /// The fields stored on the user to remember this choice.
  Map<String, dynamic> toMap() => {'field': field.name, 'order': order.name};

  /// Null when [map] is missing or unreadable, so the default applies.
  static RequestSort? fromMap(Object? map) {
    if (map is! Map) return null;
    final field = RequestSortField.fromName(map['field'] as String?);
    if (field == null) return null;
    return RequestSort(field, SortOrder.fromName(map['order'] as String?));
  }

  @override
  bool operator ==(Object other) => other is RequestSort && other.field == field && other.order == order;

  @override
  int get hashCode => Object.hash(field, order);
}
