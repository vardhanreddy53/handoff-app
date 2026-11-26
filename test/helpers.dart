import 'dart:convert';

import 'package:handoff/data/models/address.dart';
import 'package:handoff/data/models/advance.dart';
import 'package:handoff/data/models/ai_draft.dart';
import 'package:handoff/data/models/deal.dart';
import 'package:handoff/data/models/handoff.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/models/move_in_check.dart';
import 'package:handoff/data/models/offer.dart';
import 'package:handoff/data/models/photo.dart';
import 'package:handoff/data/models/request.dart';
import 'package:handoff/data/models/user.dart';

final DateTime testNow = DateTime.utc(2026, 8, 20, 14);

User testUser({
  String id = 'u1',
  String email = 'arjun.r@northeastern.edu',
  String name = 'Arjun R.',
  bool profileComplete = true,
  String? phone,
}) {
  return User(
    id: id,
    email: email,
    name: name,
    emailVerified: true,
    profileComplete: profileComplete,
    phone: phone,
    createdAt: testNow,
    lastActiveAt: testNow,
  );
}

AddressSuggestion testSuggestion({
  String street = '242 Mission Hill Ave',
  String zip = '02120',
  String city = 'Boston',
}) {
  return AddressSuggestion(
    placeId: 'p1',
    displayAddress: '$street, $city, MA $zip',
    street: street,
    city: city,
    state: 'MA',
    zip: zip,
    latitude: 42.33,
    longitude: -71.1,
  );
}

const testAddressId = '242-mission-hill-ave-02120';
const testUnitId = '${testAddressId}_2';

/// A seller moving out on Aug 31 at 6 PM Boston (22:00 UTC).
Handoff testHandoff({String id = 'h1', String userId = 'u1', HandoffRole role = HandoffRole.movingOut, DateTime? moveDate}) {
  return Handoff(
    id: id,
    userId: userId,
    addressId: testAddressId,
    unitId: testUnitId,
    role: role,
    moveDate: moveDate ?? DateTime.utc(2026, 8, 31, 22),
    createdAt: testNow,
    addressLabel: '242 Mission Hill Ave',
    unitLabel: 'Unit 2',
  );
}

Photo testPhoto(String id, {int order = 0}) => Photo(
      id: id,
      url: '',
      storagePath: 'photos/$testAddressId/u1/$id.jpg',
      uploadedBy: 'u1',
      order: order,
      takenAt: testNow,
    );

/// A real 1x1 PNG, so Image.memory can decode it in widget tests.
final testPng = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=');

LocalPhoto testLocalPhoto([String path = '/tmp/a.jpg']) => LocalPhoto(path: path, bytes: testPng);

/// The AI draft for a bed frame: title and description sure, category not sure.
AiDraft testDraft() => AiDraft(
      modelName: 'test-model',
      createdAt: testNow,
      fields: [
        AiField(name: AiDraft.titleField, suggestedValue: 'Full-size bed frame', confidence: 0.9),
        AiField(name: AiDraft.categoryField, suggestedValue: 'bed', confidence: 0.5),
        AiField(name: AiDraft.descriptionField, suggestedValue: 'Metal frame with slats.', confidence: 0.8),
      ],
    );

/// A draft item with two photos and [testDraft] applied, or a listed one with [published].
Item testItem({
  String id = 'i1',
  String sellerId = 'u1',
  ItemStatus status = ItemStatus.draft,
  AiDraft? draft,
  bool published = false,
  int photoCount = 2,
}) {
  final item = Item(
    id: id,
    sellerId: sellerId,
    sellerHandoffId: 'h1',
    addressId: testAddressId,
    unitId: testUnitId,
    unitLabel: 'Unit 2',
    expiresAt: DateTime.utc(2026, 8, 31, 22),
    createdAt: testNow,
    photos: [for (var i = 0; i < photoCount; i++) testPhoto('p$i', order: i)],
    status: status,
  )..applyDraft(draft ?? testDraft());
  if (published) {
    for (final f in item.aiDraft!.fields) {
      f.confirm();
    }
    item
      ..setCondition(ItemCondition.good)
      ..updatePrice(4000)
      ..publish(testNow);
  }
  return item;
}

/// A buyer's request on [testItem] (`i1`, sold by `u1`), from someone moving into Unit 2.
Request testRequest({
  String id = 'r1',
  String buyerId = 'u2',
  String buyerName = 'Arjun R.',
  RequestStatus status = RequestStatus.open,
  RequestType type = RequestType.buy,
  int amountCents = 4000,
  String? message,
  String unitLabel = 'Unit 2',
  bool sameUnit = true,
  DateTime? createdAt,
  int? queuePosition,
  String? dealId,
}) {
  final at = createdAt ?? testNow;
  return Request(
    id: id,
    itemId: 'i1',
    sellerId: 'u1',
    buyerId: buyerId,
    buyerHandoffId: 'h-$buyerId',
    buyerUnitId: sameUnit ? testUnitId : '${testAddressId}_9',
    buyerName: buyerName,
    buyerUnitLabel: unitLabel,
    buyerMoveDate: DateTime.utc(2026, 9, 1, 16),
    itemTitle: 'Full-size bed frame',
    isSameUnit: sameUnit,
    type: type,
    offers: [Offer(from: OfferParty.buyer, amountCents: amountCents, message: message, createdAt: at)],
    createdAt: at,
    status: status,
    queuePosition: queuePosition,
    dealId: dealId,
  );
}

/// An accepted deal on `i1` for request `r1`, with a 24-hour window from [testNow].
Deal testDeal({
  String id = 'deal1',
  int advanceCents = 0,
  DealStatus status = DealStatus.awaitingConfirmation,
  List<String> queued = const [],
  DateTime? confirmBy,
}) {
  return Deal(
    id: id,
    itemId: 'i1',
    requestId: 'r1',
    sellerId: 'u1',
    buyerId: 'u2',
    sellerHandoffId: 'h1',
    buyerHandoffId: 'h-u2',
    isSameUnit: true,
    agreedPriceCents: 4000,
    advance: Advance(requestedCents: advanceCents),
    createdAt: testNow,
    confirmBy: confirmBy ?? testNow.add(const Duration(hours: 24)),
    queuedRequestIds: queued,
    itemTitle: 'Full-size bed frame',
    sellerName: 'Maya C.',
    buyerName: 'Arjun R.',
    status: status,
  );
}

/// Two items Arjun (u2) bought from Maya (u1), as in guide 5.13: a bed frame
/// ($40, $10 advance, $30 due) and a desk ($25, no advance). $55 in all.
List<Deal> testBoughtDeals() => [
      Deal.fromMap('deal1', {...testDeal(status: DealStatus.sold, advanceCents: 1000).toMap(), 'sellerUnitLabel': 'Unit 2'}),
      Deal.fromMap('deal2', {
        ...testDeal(id: 'deal2', status: DealStatus.sold).toMap(),
        'itemId': 'i2',
        'requestId': 'r2',
        'itemTitle': 'Desk',
        'agreedPriceCents': 2500,
        'sellerUnitLabel': 'Unit 2',
      }),
    ];

/// Arjun's move-in check for those two deals, nothing answered yet.
MoveInCheck testCheck() => MoveInCheck(id: 'h-u2', buyerId: 'u2', addressId: testAddressId, entries: [])
  ..addDeals(testBoughtDeals())
  ..start(testNow);
