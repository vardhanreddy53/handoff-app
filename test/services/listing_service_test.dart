import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/data/models/ai_draft.dart';
import 'package:handoff/data/models/handoff.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/models/photo.dart';
import 'package:handoff/data/models/photo_request.dart';
import 'package:handoff/services/listing_service.dart';
import 'package:mockito/mockito.dart';

import '../helpers.dart';
import '../mocks.dart';

Matcher throwsKind(AppErrorKind kind) => throwsA(isA<AppException>().having((e) => e.kind, 'kind', kind));

void main() {
  late MockItemRepository items;
  late MockPhotoRequestRepository photoRequests;
  late MockHandoffRepository handoffs;
  late MockPhotoStorage storage;
  late MockVisionService vision;
  late ListingService service;

  void stubUploads({int? failOrder}) {
    when(storage.upload(
      any,
      folder: anyNamed('folder'),
      uploadedBy: anyNamed('uploadedBy'),
      kind: anyNamed('kind'),
      order: anyNamed('order'),
    )).thenAnswer((inv) async {
      final order = inv.namedArguments[#order] as int;
      if (order == failOrder) throw const AppException('Upload failed.', kind: AppErrorKind.network);
      return testPhoto('up$order', order: order);
    });
  }

  setUp(() {
    items = MockItemRepository();
    photoRequests = MockPhotoRequestRepository();
    handoffs = MockHandoffRepository();
    storage = MockPhotoStorage();
    vision = MockVisionService();
    service = ListingService(
      items: items,
      photoRequests: photoRequests,
      handoffs: handoffs,
      storage: storage,
      vision: vision,
      clock: () => testNow,
    );
    when(items.newId()).thenReturn('new-item');
    when(items.create(any)).thenAnswer((_) async => 'new-item');
    when(handoffs.getById('h1')).thenAnswer((_) async => testHandoff());
    when(vision.modelName).thenReturn('test-model');
    when(vision.recognizeItem(any)).thenAnswer((_) async => testDraft());
    when(photoRequests.findOpenForItem(any, sellerId: anyNamed('sellerId'))).thenAnswer((_) async => []);
  });

  test('prepareDrafting gets the vision model ready in the background', () {
    when(vision.prepare()).thenAnswer((_) async {});
    service.prepareDrafting();
    verify(vision.prepare()).called(1);
  });

  group('createDraft (FR-8, FR-9)', () {
    test('uploads the photos, drafts the listing, and saves a draft item', () async {
      stubUploads();

      final item = await service.createDraft(
        userId: 'u1',
        handoffId: 'h1',
        photos: [testLocalPhoto('/a.jpg'), testLocalPhoto('/b.jpg')],
      );

      final folders = verify(storage.upload(
        any,
        folder: captureAnyNamed('folder'),
        uploadedBy: 'u1',
        kind: PhotoKind.listing,
        order: anyNamed('order'),
      )).captured;
      expect(folders, ['photos/$testAddressId/u1', 'photos/$testAddressId/u1']);
      final sent = verify(vision.recognizeItem(captureAny)).captured.single as List<Uint8List>;
      expect(sent, hasLength(2));

      final saved = verify(items.create(captureAny)).captured.single as Item;
      expect(saved.id, 'new-item');
      expect(saved.status, ItemStatus.draft);
      expect(saved.sellerHandoffId, 'h1');
      expect(saved.unitId, testUnitId);
      expect(saved.unitLabel, 'Unit 2');
      expect(saved.expiresAt, DateTime.utc(2026, 8, 31, 22), reason: 'expires at move-out (FR-25)');
      expect(saved.sortedPhotos.map((p) => p.id), ['up0', 'up1']);
      expect(saved.title, 'Full-size bed frame');
      expect(saved.priceCents, isNull, reason: 'the AI never sets a price (FR-10)');
      expect(item.unconfirmedCount, 3);
    });

    test('keeps the photos when recognition fails (US-3)', () async {
      stubUploads();
      when(vision.recognizeItem(any))
          .thenThrow(const AppException('Recognition took too long.', kind: AppErrorKind.network));

      final item = await service.createDraft(userId: 'u1', handoffId: 'h1', photos: [testLocalPhoto()]);

      expect(item.aiDraft!.recognitionFailed, isTrue);
      expect(item.aiDraft!.errorMessage, 'Recognition took too long.');
      expect(item.photos, hasLength(1));
      verify(items.create(any)).called(1);
    });

    test('if one upload fails, the others are deleted and nothing is saved (NFR-10)', () async {
      stubUploads(failOrder: 1);

      await expectLater(
        service.createDraft(userId: 'u1', handoffId: 'h1', photos: [testLocalPhoto(), testLocalPhoto()]),
        throwsKind(AppErrorKind.network),
      );
      verify(storage.delete('photos/$testAddressId/u1/up0.jpg')).called(1);
      verifyNever(items.create(any));
    });

    test('rejects no photos or more than five', () async {
      await expectLater(service.createDraft(userId: 'u1', handoffId: 'h1', photos: []), throwsKind(AppErrorKind.validation));
      await expectLater(
        service.createDraft(userId: 'u1', handoffId: 'h1', photos: List.filled(6, testLocalPhoto())),
        throwsKind(AppErrorKind.validation),
      );
    });

    test("rejects someone else's move, a move in, or a move-out that has passed", () async {
      when(handoffs.getById('other')).thenAnswer((_) async => testHandoff(id: 'other', userId: 'u9'));
      when(handoffs.getById('in')).thenAnswer((_) async => testHandoff(id: 'in', role: HandoffRole.movingIn));
      when(handoffs.getById('past')).thenAnswer((_) async => testHandoff(id: 'past', moveDate: testNow));

      await expectLater(service.sellerHandoff('u1', 'other'), throwsKind(AppErrorKind.notFound));
      await expectLater(service.sellerHandoff('u1', 'missing'), throwsKind(AppErrorKind.notFound));
      await expectLater(service.sellerHandoff('u1', 'in'), throwsKind(AppErrorKind.validation));
      await expectLater(service.sellerHandoff('u1', 'past'), throwsKind(AppErrorKind.validation));
    });
  });

  test('retryRecognition uses the saved photos', () async {
    final item = testItem(draft: AiDraft.failed(modelName: 'm', message: 'No.', createdAt: testNow));
    when(storage.download(any)).thenAnswer((_) async => testPng);

    final updated = await service.retryRecognition(item, userId: 'u1');

    verify(storage.download('photos/$testAddressId/u1/p0.jpg')).called(1);
    expect(updated.aiDraft!.recognitionFailed, isFalse);
    expect(updated.title, 'Full-size bed frame');
    verify(items.update(item)).called(1);
  });

  group('publish', () {
    Item ready() => testItem()
      ..aiDraft!.fields.forEach((f) => f.confirm())
      ..setCondition(ItemCondition.good)
      ..updatePrice(4000);

    test('makes the item available', () async {
      final item = await service.publish(ready(), userId: 'u1');
      expect(item.status, ItemStatus.available);
      expect(item.publishedAt, testNow);
      verify(items.update(item)).called(1);
    });

    test('is refused until every yellow field is checked', () async {
      await expectLater(service.publish(testItem(), userId: 'u1'), throwsKind(AppErrorKind.validation));
      verifyNever(items.update(any));
    });

    test("is refused for someone else's item, a listed item, or after move-out", () async {
      await expectLater(service.publish(ready(), userId: 'u2'), throwsKind(AppErrorKind.permission));
      await expectLater(service.publish(testItem(published: true), userId: 'u1'), throwsKind(AppErrorKind.validation));
      final late = ListingService(
        items: items,
        photoRequests: photoRequests,
        handoffs: handoffs,
        storage: storage,
        vision: vision,
        clock: () => DateTime.utc(2026, 9, 1),
      );
      await expectLater(late.publish(ready(), userId: 'u1'), throwsKind(AppErrorKind.validation));
    });
  });

  group('managing a listed item (FR-11)', () {
    test('saveChanges saves a new price', () async {
      final item = testItem(published: true)..updatePrice(3000);
      await service.saveChanges(item, userId: 'u1');
      verify(items.update(item)).called(1);
    });

    test('saveChanges is refused when sold or when the price is missing', () async {
      final sold = testItem(published: true)..status = ItemStatus.sold;
      await expectLater(service.saveChanges(sold, userId: 'u1'), throwsKind(AppErrorKind.validation));
      final noPrice = testItem(published: true)..setFree(false);
      await expectLater(service.saveChanges(noPrice, userId: 'u1'), throwsKind(AppErrorKind.validation));
      verifyNever(items.update(any));
    });

    test('adding photos answers open photo requests (FR-12)', () async {
      stubUploads();
      final request =
          PhotoRequest(id: 'r1', itemId: 'i1', sellerId: 'u1', buyerId: 'u2', createdAt: testNow);
      when(photoRequests.findOpenForItem('i1', sellerId: 'u1')).thenAnswer((_) async => [request]);
      final item = testItem(published: true);

      await service.addPhotos(item, [testLocalPhoto()], userId: 'u1');

      verify(storage.upload(
        any,
        folder: anyNamed('folder'),
        uploadedBy: 'u1',
        kind: PhotoKind.requested,
        order: 2,
      )).called(1);
      expect(item.photos, hasLength(3));
      verify(items.update(item)).called(1);
      expect(request.status, PhotoRequestStatus.fulfilled);
      verify(photoRequests.update(request)).called(1);
    });

    test('adding photos past five is refused', () async {
      await expectLater(
        service.addPhotos(testItem(published: true, photoCount: 4), [testLocalPhoto(), testLocalPhoto()], userId: 'u1'),
        throwsKind(AppErrorKind.validation),
      );
    });

    test('removePhoto keeps at least one photo and deletes the file', () async {
      final item = testItem(published: true);
      await service.removePhoto(item, 'p1', userId: 'u1');
      expect(item.photos.map((p) => p.id), ['p0']);
      verify(storage.delete('photos/$testAddressId/u1/p1.jpg')).called(1);

      await expectLater(service.removePhoto(item, 'p0', userId: 'u1'), throwsKind(AppErrorKind.validation));
    });

    test('removeItem takes the listing down', () async {
      final item = testItem(published: true);
      await service.removeItem(item, userId: 'u1');
      expect(item.status, ItemStatus.removed);
      verify(items.update(item)).called(1);
    });
  });

  test('discardDraft deletes the draft and its photos', () async {
    final draft = testItem();
    await service.discardDraft(draft, userId: 'u1');
    verify(items.delete('i1')).called(1);
    verify(storage.delete(any)).called(2);

    await expectLater(service.discardDraft(testItem(published: true), userId: 'u1'), throwsKind(AppErrorKind.validation));
  });

  test("getItem hides removed items and other sellers' items", () async {
    when(items.getById('gone')).thenAnswer((_) async => testItem(id: 'gone')..status = ItemStatus.removed);
    when(items.getById('theirs')).thenAnswer((_) async => testItem(id: 'theirs', sellerId: 'u9'));
    when(items.getById('mine')).thenAnswer((_) async => testItem(id: 'mine'));

    await expectLater(service.getItem('gone', userId: 'u1'), throwsKind(AppErrorKind.notFound));
    await expectLater(service.getItem('theirs', userId: 'u1'), throwsKind(AppErrorKind.permission));
    expect((await service.getItem('mine', userId: 'u1')).id, 'mine');
  });

  group('requestMorePhotos (FR-12)', () {
    test('saves an open request with the trimmed note', () async {
      when(photoRequests.create(any)).thenAnswer((_) async => 'r1');
      final request = await service.requestMorePhotos(testItem(published: true), buyerId: 'u2', note: '  The back  ');

      final saved = verify(photoRequests.create(captureAny)).captured.single as PhotoRequest;
      expect([saved.sellerId, saved.buyerId, saved.note, saved.status], ['u1', 'u2', 'The back', PhotoRequestStatus.open]);
      expect(request.id, 'r1');
    });

    test('is refused for your own item or an item that is not listed', () async {
      await expectLater(service.requestMorePhotos(testItem(published: true), buyerId: 'u1'), throwsKind(AppErrorKind.validation));
      await expectLater(service.requestMorePhotos(testItem(), buyerId: 'u2'), throwsKind(AppErrorKind.validation));
    });
  });
}
