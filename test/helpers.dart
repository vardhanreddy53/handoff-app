import 'dart:convert';

import 'package:handoff/data/models/address.dart';
import 'package:handoff/data/models/ai_draft.dart';
import 'package:handoff/data/models/handoff.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/models/photo.dart';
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
