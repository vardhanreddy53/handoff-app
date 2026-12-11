import 'package:handoff/data/models/handoff.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/models/photo.dart';

import '../../helpers.dart';

/// The buyer: moving into Unit 2 at the test address.
const String buyerId = 'buyer';

Handoff buyerHandoff({String id = 'in', String addressId = 'addr', String unitId = 'addr_2', String unitLabel = 'Unit 2'}) =>
    Handoff(
      id: id,
      userId: buyerId,
      addressId: addressId,
      unitId: unitId,
      role: HandoffRole.movingIn,
      moveDate: DateTime.utc(2026, 9, 1, 16),
      createdAt: testNow,
      addressLabel: '242 Mission Hill Ave',
      unitLabel: unitLabel,
    );

/// A published item for sale at the test address.
Item listed(
  String id, {
  String title = 'Desk',
  int priceCents = 2000,
  bool free = false,
  String unitId = 'addr_2',
  String unitLabel = 'Unit 2',
  String sellerId = 'seller',
  ItemCategory category = ItemCategory.desk,
  String otherCategory = '',
  String description = '',
  int listedDay = 20,
  int moveOutDay = 31,
  ItemStatus status = ItemStatus.available,
}) {
  return Item(
    id: id,
    sellerId: sellerId,
    sellerHandoffId: 'out-$sellerId',
    addressId: 'addr',
    unitId: unitId,
    unitLabel: unitLabel,
    title: title,
    category: category,
    otherCategory: otherCategory,
    condition: ItemCondition.good,
    description: description,
    priceCents: free ? 0 : priceCents,
    isFree: free,
    status: status,
    photos: [
      Photo(id: '$id-p', url: '', storagePath: 'photos/addr/$sellerId/$id.jpg', uploadedBy: sellerId, order: 0, takenAt: testNow),
    ],
    expiresAt: DateTime.utc(2026, 8, moveOutDay, 22),
    createdAt: DateTime.utc(2026, 8, listedDay - 1),
    publishedAt: DateTime.utc(2026, 8, listedDay),
  );
}
