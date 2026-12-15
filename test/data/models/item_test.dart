import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/data/models/ai_draft.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/models/photo.dart';
import 'package:handoff/data/models/photo_request.dart';

import '../../helpers.dart';

void main() {
  group('AiField and AiDraft (FR-9)', () {
    test('a field below 0.7 confidence is "Not sure"', () {
      expect(AiField(name: 'x', suggestedValue: 'a', confidence: 0.69).isUnsure(), isTrue);
      expect(AiField(name: 'x', suggestedValue: 'a', confidence: 0.7).isUnsure(), isFalse);
    });

    test('confirm keeps the suggestion; edit replaces it; both count as checked', () {
      final confirmed = AiField(name: 'title', suggestedValue: 'Lamp', confidence: 0.9)..confirm();
      expect([confirmed.confirmed, confirmed.value()], [true, 'Lamp']);

      final edited = AiField(name: 'title', suggestedValue: 'Lamp', confidence: 0.9)..edit('Desk lamp');
      expect([edited.confirmed, edited.value()], [true, 'Desk lamp']);
    });

    test('counts unconfirmed fields and round-trips', () {
      final draft = testDraft();
      expect(draft.unconfirmedCount(), 3);
      draft.field(AiDraft.titleField)!.confirm();
      expect(draft.unconfirmedCount(), 2);
      expect(draft.allConfirmed(), isFalse);

      final copy = AiDraft.fromMap(draft.toMap());
      expect(copy.unconfirmedCount(), 2);
      expect(copy.field(AiDraft.categoryField)!.isUnsure(), isTrue);
      expect(copy.field('price'), isNull);
    });

    test('a failed draft has nothing to confirm', () {
      final failed = AiDraft.failed(modelName: 'm', message: 'No.', createdAt: testNow);
      expect([failed.recognitionFailed, failed.allConfirmed(), failed.errorMessage], [true, true, 'No.']);
    });
  });

  group('Item', () {
    test('applyDraft fills title, category, and description, but never the price (FR-10)', () {
      final item = testItem();
      expect(item.title, 'Full-size bed frame');
      expect(item.category, ItemCategory.bed);
      expect(item.description, 'Metal frame with slats.');
      expect(item.priceCents, isNull);
      expect(item.isFree, isFalse);
    });

    test('an unknown category from the AI becomes Other', () {
      final draft = testDraft();
      draft.fields[1] = AiField(name: AiDraft.categoryField, suggestedValue: 'spaceship', confidence: 0.9);
      expect(testItem(draft: draft).category, ItemCategory.other);
    });

    test('publish is blocked until every requirement is met, in order', () {
      final item = testItem();
      expect(item.publishBlocker(), PublishBlocker.unconfirmedFields);

      item
        ..confirmField(AiDraft.titleField)
        ..setCategory(ItemCategory.bed)
        ..setDescription('Metal frame.');
      expect(item.unconfirmedCount, 0);
      expect(item.publishBlocker(), PublishBlocker.noCondition);

      item.setCondition(ItemCondition.good);
      expect(item.publishBlocker(), PublishBlocker.noPrice);

      item.setFree(true);
      expect(item.canPublish(), isTrue);
      expect(item.priceLabel, 'Free');

      item.setTitle('  ');
      expect(item.publishBlocker(), PublishBlocker.noTitle);
    });

    test('a failed draft is filled in by hand', () {
      final item = testItem(draft: AiDraft.failed(modelName: 'm', message: 'No.', createdAt: testNow));
      expect(item.title, isEmpty);
      expect(item.publishBlocker(), PublishBlocker.noTitle);
      item
        ..setTitle('Desk')
        ..setCategory(ItemCategory.desk)
        ..setCondition(ItemCondition.fair)
        ..updatePrice(2500);
      expect(item.canPublish(), isTrue);
    });

    test('an Other item says what kind of item it is before publishing', () {
      final item = testItem(published: true)..setCategory(ItemCategory.other);
      expect(item.publishBlocker(), PublishBlocker.noOtherCategory);
      expect(item.categoryLabel, 'Other');

      item.setOtherCategory('  ');
      expect(item.publishBlocker(), PublishBlocker.noOtherCategory, reason: 'blank does not count');

      item.setOtherCategory('Bike');
      expect(item.canPublish(), isTrue);
      expect(item.categoryLabel, 'Bike');
      expect(item.matchesKeyword('bike'), isTrue, reason: 'Browse search finds it (FR-41)');
      expect(Item.fromMap(item.id, item.toMap()).otherCategory, 'Bike');
    });

    test('choosing another category clears what was typed for Other', () {
      final item = testItem()
        ..setCategory(ItemCategory.other)
        ..setOtherCategory('Bike')
        ..setCategory(ItemCategory.desk);
      expect(item.otherCategory, isEmpty);
      expect(item.categoryLabel, 'Desk');

      item.setOtherCategory('Printer');
      expect(item.otherCategory, isEmpty, reason: 'only Other takes a typed kind');
    });

    test('publish makes it available and records the date listed', () {
      final item = testItem(published: true);
      expect(item.status, ItemStatus.available);
      expect(item.publishedAt, testNow);
      expect(item.priceLabel, r'$40');
      expect(() => testItem().publish(testNow), throwsStateError);
    });

    test('turning Free off clears the price so the seller must set one', () {
      final item = testItem(published: true)..setFree(true);
      expect([item.isFree, item.priceCents], [true, 0]);
      item.setFree(false);
      expect([item.isFree, item.priceCents], [false, null]);
      item.updatePrice(1500);
      expect(item.priceLabel, r'$15');
    });

    test('photos: at most 5, cover first, reorder and remove', () {
      final item = testItem(photoCount: 4)..addPhoto(testPhoto('p9'));
      expect(item.photos, hasLength(5));
      expect(item.sortedPhotos.last.id, 'p9');
      expect(() => item.addPhoto(testPhoto('p10')), throwsStateError);

      item.reorderPhotos(['p9', 'p0']);
      expect(item.sortedPhotos.map((p) => p.id).take(2), ['p9', 'p0']);

      item.removePhoto('p9');
      expect(item.photos.map((p) => p.id), isNot(contains('p9')));
    });

    test('sold items are locked; removed and expired ones are not editable (FR-11)', () {
      final item = testItem(published: true);
      expect([item.isLocked(), item.isEditable], [false, true]);
      item.status = ItemStatus.sold;
      expect([item.isLocked(), item.isEditable], [true, false]);
      item.status = ItemStatus.available;
      item.remove(testNow);
      expect([item.status, item.isEditable], [ItemStatus.removed, false]);
    });

    test('expires at the seller move-out time (FR-25)', () {
      final item = testItem();
      expect(item.isExpired(DateTime.utc(2026, 8, 31, 21, 59)), isFalse);
      expect(item.isExpired(DateTime.utc(2026, 8, 31, 22)), isTrue);
    });

    test('matchesKeyword checks title, category, and description (FR-41)', () {
      final item = testItem();
      expect(item.matchesKeyword('BED'), isTrue);
      expect(item.matchesKeyword('slats'), isTrue);
      expect(item.matchesKeyword('sofa'), isFalse);
      expect(item.matchesKeyword('  '), isTrue);
    });

    test('round-trips through a map, and copy is independent', () {
      final item = testItem(published: true);
      final copy = Item.fromMap(item.id, item.toMap());
      expect(copy.title, item.title);
      expect(copy.category, ItemCategory.bed);
      expect(copy.condition, ItemCondition.good);
      expect(copy.priceCents, 4000);
      expect(copy.photos.map((p) => p.id), ['p0', 'p1']);
      expect(copy.aiDraft!.allConfirmed(), isTrue);
      expect(copy.publishedAt, testNow);
      expect(copy.unitLabel, 'Unit 2');

      final edited = item.copy()..setTitle('Changed');
      expect(item.title, 'Full-size bed frame');
      expect(edited.title, 'Changed');
    });

    test('unknown enum names load as null or defaults', () {
      final item = Item.fromMap('x', {'category': 'nope', 'condition': 'nope', 'status': 'nope'});
      expect([item.category, item.condition, item.status], [null, null, ItemStatus.draft]);
      expect(item.otherCategory, isEmpty, reason: 'items saved before otherCategory existed');
    });
  });

  test('Photo round-trips', () {
    final photo = Photo.fromMap(testPhoto('p1', order: 3).toMap());
    expect([photo.id, photo.order, photo.kind, photo.takenAt], ['p1', 3, PhotoKind.listing, testNow]);
    expect(PhotoKind.fromName('moveIn'), PhotoKind.moveIn);
  });

  test('PhotoRequest fulfill, cancel, and round-trip (FR-12)', () {
    final request = PhotoRequest(id: 'r1', itemId: 'i1', sellerId: 'u1', buyerId: 'u2', note: 'Back side', createdAt: testNow);
    expect(request.isOpen, isTrue);
    request.fulfill(testNow);
    final copy = PhotoRequest.fromMap('r1', request.toMap());
    expect([copy.status, copy.fulfilledAt, copy.note], [PhotoRequestStatus.fulfilled, testNow, 'Back side']);
    expect((copy..cancel()).status, PhotoRequestStatus.cancelled);
  });
}
