import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/data/models/ai_draft.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/repositories/photo_picker.dart';
import 'package:handoff/features/listing/controllers/listing_controller.dart';
import 'package:mockito/mockito.dart';

import '../../helpers.dart';
import '../../mocks.dart';

void main() {
  late MockListingService service;
  late MockPhotoPicker picker;

  setUp(() {
    service = MockListingService();
    picker = MockPhotoPicker();
    when(service.sellerHandoff('u1', 'h1')).thenAnswer((_) async => testHandoff());
  });

  Future<ListingController> newListing({String? handoffId = 'h1', String? draftId}) async {
    final c = ListingController(service, picker, userId: 'u1', handoffId: handoffId, draftId: draftId);
    addTearDown(c.dispose);
    await pumpEventQueue();
    return c;
  }

  void stubDraft(Item item) => when(service.createDraft(
        userId: anyNamed('userId'),
        handoffId: anyNamed('handoffId'),
        photos: anyNamed('photos'),
      )).thenAnswer((_) async => item);

  test('a new item starts on photos with the place in the header', () async {
    final c = await newListing();
    expect(c.step, ListingStep.photos);
    expect(c.placeLabel, '242 Mission Hill Ave, Unit 2');
    expect(c.canDraft, isFalse);
  });

  test('shows how far the drafting model download is, and stops listening when closed', () async {
    final progress = StreamController<int?>.broadcast();
    when(service.draftingPercent).thenReturn(10);
    when(service.draftingProgress).thenAnswer((_) => progress.stream);
    // Not newListing(): this test disposes the controller itself.
    final c = ListingController(service, picker, userId: 'u1', handoffId: 'h1');
    await pumpEventQueue();
    expect(c.modelDownloadPercent, 10);

    progress.add(55);
    await pumpEventQueue();
    expect(c.modelDownloadPercent, 55);
    progress.add(null);
    await pumpEventQueue();
    expect(c.modelDownloadPercent, isNull, reason: 'done');
    expect(progress.hasListener, isTrue);
    c.dispose();
    expect(progress.hasListener, isFalse);
  });

  test('a new item starts getting the drafting model ready; a saved draft does not', () async {
    await newListing();
    verify(service.prepareDrafting()).called(1);

    when(service.getItem('d1', userId: 'u1')).thenAnswer((_) async => testItem());
    await newListing(handoffId: null, draftId: 'd1');
    verifyNever(service.prepareDrafting());
  });

  test('picking asks only for the photos still allowed (FR-8)', () async {
    when(picker.pick(any, limit: anyNamed('limit')))
        .thenAnswer((inv) async => List.generate(inv.namedArguments[#limit] as int, (i) => testLocalPhoto('/$i')));
    final c = await newListing();

    await c.pickPhotos(PhotoSource.gallery);
    expect(c.photos, hasLength(Item.maxPhotos));
    expect(c.canAddPhoto, isFalse);

    c.removePhoto(0);
    expect(c.photosLeft, 1);
    await c.pickPhotos(PhotoSource.camera);
    verify(picker.pick(PhotoSource.camera, limit: 1)).called(1);
  });

  test('a camera permission error is shown', () async {
    when(picker.pick(any, limit: anyNamed('limit'))).thenThrow(
      const AppException('Allow camera access in Settings to take photos.', kind: AppErrorKind.permission),
    );
    final c = await newListing();
    await c.pickPhotos(PhotoSource.camera);
    expect(c.error?.message, contains('camera access'));
  });

  test('Next drafts the listing and opens the review', () async {
    when(picker.pick(any, limit: anyNamed('limit'))).thenAnswer((_) async => [testLocalPhoto()]);
    stubDraft(testItem());
    final c = await newListing();
    await c.pickPhotos(PhotoSource.camera);

    await c.createDraft();

    expect(c.step, ListingStep.review);
    expect(c.photos, isEmpty);
    expect(c.publishLabel, 'Confirm 3 fields to publish');
  });

  test('a failed upload keeps the photos for another try (NFR-10)', () async {
    when(picker.pick(any, limit: anyNamed('limit'))).thenAnswer((_) async => [testLocalPhoto()]);
    when(service.createDraft(userId: anyNamed('userId'), handoffId: anyNamed('handoffId'), photos: anyNamed('photos')))
        .thenThrow(const AppException("Your photos didn't upload.", kind: AppErrorKind.network));
    final c = await newListing();
    await c.pickPhotos(PhotoSource.camera);

    await c.createDraft();

    expect(c.step, ListingStep.photos);
    expect(c.photos, hasLength(1));
    expect(c.error?.canRetry, isTrue);
    expect(c.hasUnsavedWork, isTrue);
  });

  test('when recognition fails: try again, or fill in by hand (US-3)', () async {
    final failed = testItem(draft: AiDraft.failed(modelName: 'm', message: 'No.', createdAt: testNow));
    when(picker.pick(any, limit: anyNamed('limit'))).thenAnswer((_) async => [testLocalPhoto()]);
    stubDraft(failed);
    when(service.retryRecognition(any, userId: anyNamed('userId'))).thenAnswer((_) async => testItem());
    final c = await newListing();
    await c.pickPhotos(PhotoSource.camera);
    await c.createDraft();
    expect(c.step, ListingStep.failed);

    c.fillByHand();
    expect(c.step, ListingStep.review);
    expect(c.publishLabel, 'Add a title to publish');

    await c.retryRecognition();
    expect(c.step, ListingStep.review);
    expect(c.item!.title, 'Full-size bed frame');
  });

  test('the publish label says what is missing, then publishes (FR-9, FR-10)', () async {
    when(picker.pick(any, limit: anyNamed('limit'))).thenAnswer((_) async => [testLocalPhoto()]);
    stubDraft(testItem());
    when(service.publish(any, userId: anyNamed('userId'))).thenAnswer((inv) async {
      return (inv.positionalArguments.first as Item)..publish(testNow);
    });
    final c = await newListing();
    await c.pickPhotos(PhotoSource.camera);
    await c.createDraft();

    c.edit((i) => i.confirmField(AiDraft.titleField));
    expect(c.publishLabel, 'Confirm 2 fields to publish');
    c
      ..edit((i) => i.confirmField(AiDraft.categoryField))
      ..edit((i) => i.setDescription('Metal frame.'));
    expect(c.publishLabel, 'Pick a condition to publish');
    c.edit((i) => i.setCondition(ItemCondition.good));
    expect(c.publishLabel, 'Set a price to publish');
    expect(c.canPublish, isFalse);
    c.edit((i) => i.setFree(true));
    expect(c.publishLabel, 'Publish item');

    await c.publish();
    expect(c.step, ListingStep.published);
    expect(c.hasUnsavedWork, isFalse);

    c.startAnother();
    expect(c.step, ListingStep.photos);
    expect(c.item, isNull);
  });

  test('finishing a saved draft opens it in review', () async {
    when(service.getItem('i1', userId: 'u1')).thenAnswer((_) async => testItem());
    final c = await newListing(handoffId: null, draftId: 'i1');
    expect(c.step, ListingStep.review);
    expect(c.canAddAnother, isTrue);
  });

  test('a listed item or no move at all cannot be opened here', () async {
    when(service.getItem('i1', userId: 'u1')).thenAnswer((_) async => testItem(published: true));
    expect((await newListing(handoffId: null, draftId: 'i1')).step, ListingStep.unavailable);
    expect((await newListing(handoffId: null)).step, ListingStep.unavailable);
  });

  test('adding a photo on review uploads it to the draft', () async {
    final draft = testItem();
    when(service.getItem('i1', userId: 'u1')).thenAnswer((_) async => draft);
    when(picker.pick(any, limit: anyNamed('limit'))).thenAnswer((_) async => [testLocalPhoto()]);
    when(service.addPhotos(any, any, userId: anyNamed('userId'))).thenAnswer((_) async => draft);
    final c = await newListing(handoffId: null, draftId: 'i1');

    await c.pickPhotos(PhotoSource.gallery);

    verify(picker.pick(PhotoSource.gallery, limit: 3)).called(1);
    verify(service.addPhotos(draft, any, userId: 'u1')).called(1);
  });

  test('keep or delete the draft when leaving', () async {
    final draft = testItem();
    when(service.getItem('i1', userId: 'u1')).thenAnswer((_) async => draft);
    final c = await newListing(handoffId: null, draftId: 'i1');
    expect(c.hasUnsavedWork, isTrue);

    expect(await c.saveDraft(), isTrue);
    verify(service.saveDraft(draft, userId: 'u1')).called(1);
    expect(await c.discardDraft(), isTrue);
    verify(service.discardDraft(draft, userId: 'u1')).called(1);
  });
}
