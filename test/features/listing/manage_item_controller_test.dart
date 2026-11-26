import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/models/photo_request.dart';
import 'package:handoff/data/repositories/photo_picker.dart';
import 'package:handoff/features/listing/controllers/manage_item_controller.dart';
import 'package:mockito/mockito.dart';

import '../../helpers.dart';
import '../../mocks.dart';

void main() {
  late MockListingService service;
  late MockPhotoPicker picker;
  late StreamController<Item?> itemStream;
  late StreamController<List<PhotoRequest>> requestStream;

  setUp(() {
    service = MockListingService();
    picker = MockPhotoPicker();
    itemStream = StreamController<Item?>();
    requestStream = StreamController<List<PhotoRequest>>();
    when(service.watchItem('i1')).thenAnswer((_) => itemStream.stream);
    when(service.watchPhotoRequests(any)).thenAnswer((_) => requestStream.stream);
    addTearDown(itemStream.close);
    addTearDown(requestStream.close);
  });

  Future<ManageItemController> open([Item? item]) async {
    final c = ManageItemController(service, picker, itemId: 'i1', userId: 'u1');
    addTearDown(c.dispose);
    itemStream.add(item ?? testItem(published: true));
    await pumpEventQueue();
    return c;
  }

  test('loads the item and its open photo requests (FR-12)', () async {
    final c = await open();
    requestStream.add([PhotoRequest(id: 'r1', itemId: 'i1', sellerId: 'u1', buyerId: 'u2', createdAt: testNow)]);
    await pumpEventQueue();

    expect(c.loading, isFalse);
    expect(c.item!.title, 'Full-size bed frame');
    expect(c.photoRequests, hasLength(1));
    expect(c.canEdit, isTrue);
    expect(c.canSave, isFalse, reason: 'nothing changed yet');
  });

  test('edits stay local until saved, and live updates do not overwrite them', () async {
    final c = await open();
    c.edit((i) => i.updatePrice(3000));
    expect(c.dirty, isTrue);
    expect(c.canSave, isTrue);

    final newer = testItem(published: true, photoCount: 3);
    itemStream.add(newer);
    await pumpEventQueue();
    expect(c.item!.priceCents, 3000, reason: 'the typed price is kept');
    expect(c.item!.photos, hasLength(3), reason: 'photos follow the saved item');

    expect(await c.save(), isTrue);
    final saved = verify(service.saveChanges(captureAny, userId: 'u1')).captured.single as Item;
    expect(saved.priceCents, 3000);
    expect(c.dirty, isFalse);
  });

  test('undo puts back the saved values', () async {
    final c = await open();
    c
      ..edit((i) => i.setTitle('Something else'))
      ..discardChanges();
    expect(c.item!.title, 'Full-size bed frame');
    expect(c.dirty, isFalse);
  });

  test('cannot save an invalid price', () async {
    final c = await open();
    c.edit((i) => i.updatePrice(null));
    expect(c.canSave, isFalse);
  });

  test('a sold item is locked (FR-11)', () async {
    final c = await open(testItem(published: true)..status = ItemStatus.sold);
    expect(c.canEdit, isFalse);
    c.edit((i) => i.setTitle('x'));
    expect(c.dirty, isFalse);
  });

  test('add and remove photos go through the service', () async {
    when(picker.pick(any, limit: anyNamed('limit'))).thenAnswer((_) async => [testLocalPhoto()]);
    when(service.addPhotos(any, any, userId: anyNamed('userId'))).thenAnswer((inv) async => inv.positionalArguments.first as Item);
    final c = await open();

    await c.addPhotos(PhotoSource.camera);
    verify(picker.pick(PhotoSource.camera, limit: 3)).called(1);
    verify(service.addPhotos(any, any, userId: 'u1')).called(1);

    expect(c.canRemovePhoto, isTrue);
    await c.removePhoto('p1');
    verify(service.removePhoto(any, 'p1', userId: 'u1')).called(1);
  });

  test('remove takes the listing down', () async {
    final c = await open();
    expect(await c.remove(), isTrue);
    expect(c.removed, isTrue);
    verify(service.removeItem(any, userId: 'u1')).called(1);
  });

  test('errors are shown and a missing item says so', () async {
    when(service.saveChanges(any, userId: anyNamed('userId')))
        .thenThrow(const AppException('No connection.', kind: AppErrorKind.network));
    final c = await open();
    c.edit((i) => i.updatePrice(3000));
    expect(await c.save(), isFalse);
    expect(c.error?.message, 'No connection.');
    expect(c.dirty, isTrue);

    itemStream.add(null);
    await pumpEventQueue();
    expect(c.item, isNull);
  });
}
