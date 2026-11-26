import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/data/models/browse_sort.dart';
import 'package:handoff/data/models/user.dart';

import '../../helpers.dart';

void main() {
  test('labels read as plain words (NFR-7)', () {
    expect(BrowseSort.standard.label, 'Lowest price');
    expect(const BrowseSort(BrowseSortField.dateListed, SortOrder.descending).label, 'Newest listed');
    expect(const BrowseSort(BrowseSortField.moveOutDate, SortOrder.ascending).label, 'Moving out soonest');
  });

  test('round-trips through a map, and bad data falls back to null', () {
    const sort = BrowseSort(BrowseSortField.unit, SortOrder.descending);
    expect(BrowseSort.fromMap(sort.toMap()), sort);
    expect(BrowseSort.fromMap(null), isNull);
    expect(BrowseSort.fromMap({'field': 'nonsense'}), isNull);
    expect(BrowseSort.fromMap({'field': 'price'}), BrowseSort.standard);
  });

  test('newest listed is the natural order for date listed', () {
    expect(BrowseSortField.dateListed.naturalOrder, SortOrder.descending);
    expect(BrowseSortField.price.naturalOrder, SortOrder.ascending);
    expect(SortOrder.ascending.flipped, SortOrder.descending);
  });

  test('User saves and loads the remembered sort (FR-17)', () {
    final user = testUser()..savedBrowseSort = const BrowseSort(BrowseSortField.dateListed, SortOrder.descending);
    expect(User.fromMap(user.id, user.toMap()).savedBrowseSort, user.savedBrowseSort);
    expect(User.fromMap('u', {'email': 'a@northeastern.edu'}).savedBrowseSort, isNull);
  });
}
