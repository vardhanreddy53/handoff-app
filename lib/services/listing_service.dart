import 'dart:async';
import 'dart:typed_data';

import '../core/errors/app_exception.dart';
import '../data/models/ai_draft.dart';
import '../data/models/handoff.dart';
import '../data/models/item.dart';
import '../data/models/photo.dart';
import '../data/models/photo_request.dart';
import '../data/repositories/handoff_repository.dart';
import '../data/repositories/item_repository.dart';
import '../data/repositories/photo_request_repository.dart';
import '../data/repositories/photo_storage.dart';
import 'vision_service.dart';

/// Listing an item: photos, the AI draft, publishing, editing, removing, and
/// photo requests (US-3, FR-8 to FR-12).
///
/// A draft is saved as soon as its photos are uploaded, so the seller can leave
/// and come back, and a failed recognition never loses their photos (NFR-10).
/// Alerts for photo requests are sent once NotificationService exists (FR-30).
class ListingService {
  /// Creates the service with its repositories, photo storage, and the vision
  /// service. [clock] sets the current time in tests.
  ListingService({
    required this._items,
    required this._photoRequests,
    required this._handoffs,
    required this._storage,
    required this._vision,
    DateTime Function()? clock,
  }) : _now = clock ?? (() => DateTime.now().toUtc());

  final ItemRepository _items;
  final PhotoRequestRepository _photoRequests;
  final HandoffRepository _handoffs;
  final PhotoStorage _storage;
  final VisionService _vision;
  final DateTime Function() _now;

  static const AppException _notYours =
      AppException('Only the person who listed this item can change it.', kind: AppErrorKind.permission);

  /// The seller's moving-out handoff that new items are listed under.
  Future<Handoff> sellerHandoff(String userId, String handoffId) async {
    final handoff = await _handoffs.getById(handoffId);
    if (handoff == null || handoff.userId != userId || !handoff.isActive) {
      throw const AppException("We couldn't find this move. Go back to Home and try again.",
          kind: AppErrorKind.notFound);
    }
    if (!handoff.isMovingOut) {
      throw const AppException('Only people moving out can list items.', kind: AppErrorKind.validation);
    }
    if (!_now().isBefore(handoff.moveDate)) {
      throw const AppException('Your move-out time has passed, so you can no longer list items.',
          kind: AppErrorKind.validation);
    }
    return handoff;
  }

  /// Starts the one-time download of the on-device drafting model, so it's
  /// ready by the time the seller has taken photos. Runs in the background.
  void prepareDrafting() => unawaited(_vision.prepare());

  /// How far that download is, from 0 to 100, or null when nothing is downloading.
  int? get draftingPercent => _vision.preparePercent;

  /// Each change to [draftingPercent].
  Stream<int?> get draftingProgress => _vision.prepareProgress;

  /// Uploads the photos and asks the vision model for a draft at the same
  /// time, then saves the draft item (FR-8, FR-9, NFR-1). If recognition fails,
  /// the draft is still saved with its photos, marked as failed.
  Future<Item> createDraft({
    required String userId,
    required String handoffId,
    required List<LocalPhoto> photos,
  }) async {
    _checkPhotoCount(photos.length);
    final handoff = await sellerHandoff(userId, handoffId);

    final draftFuture = _recognize(() async => [for (final p in photos) p.bytes]);
    final saved = await _uploadAll(photos, handoff.addressId, userId, PhotoKind.listing, firstOrder: 0);
    final draft = await draftFuture;

    final now = _now();
    final item = Item(
      id: _items.newId(),
      sellerId: userId,
      sellerHandoffId: handoff.id,
      addressId: handoff.addressId,
      unitId: handoff.unitId,
      unitLabel: handoff.unitLabel,
      expiresAt: handoff.moveDate,
      createdAt: now,
      photos: saved,
    )..applyDraft(draft);
    try {
      await _items.create(item);
    } catch (_) {
      await _deleteQuietly(saved);
      rethrow;
    }
    return item;
  }

  /// "Try again" after recognition failed. Uses the saved photos.
  Future<Item> retryRecognition(Item item, {required String userId}) async {
    _checkOwner(item, userId);
    final draft = await _recognize(
      () => Future.wait([for (final p in item.sortedPhotos) _storage.download(p.storagePath)]),
    );
    item
      ..applyDraft(draft)
      ..updatedAt = _now();
    await _items.update(item);
    return item;
  }

  /// Saves a draft as it is, so the seller can finish it later.
  Future<void> saveDraft(Item item, {required String userId}) async {
    _checkOwner(item, userId);
    item.updatedAt = _now();
    await _items.update(item);
  }

  /// Makes the item visible to everyone at the address (FR-9, FR-10).
  Future<Item> publish(Item item, {required String userId}) async {
    _checkOwner(item, userId);
    if (!item.isDraft) throw const AppException('This item is already listed.', kind: AppErrorKind.validation);
    _checkDetails(item);
    final now = _now();
    if (item.isExpired(now)) {
      throw const AppException('Your move-out time has passed, so this item can no longer be listed.',
          kind: AppErrorKind.validation);
    }
    item.publish(now);
    await _items.update(item);
    return item;
  }

  /// Saves edits to a listed item: price, details (FR-11).
  Future<void> saveChanges(Item item, {required String userId}) async {
    _checkEditable(item, userId);
    _checkDetails(item);
    item.updatedAt = _now();
    await _items.update(item);
  }

  /// Adds photos to an item. On a listed item, this also answers any open
  /// photo requests (FR-12).
  Future<Item> addPhotos(Item item, List<LocalPhoto> photos, {required String userId}) async {
    _checkEditable(item, userId);
    if (photos.isEmpty) return item;
    if (item.photos.length + photos.length > Item.maxPhotos) {
      throw AppException('An item can have up to ${Item.maxPhotos} photos.', kind: AppErrorKind.validation);
    }
    final open = item.isAvailable()
        ? await _photoRequests.findOpenForItem(item.id, sellerId: userId)
        : const <PhotoRequest>[];
    final kind = open.isEmpty ? PhotoKind.listing : PhotoKind.requested;
    final saved = await _uploadAll(photos, item.addressId, userId, kind, firstOrder: item.photos.length);

    final now = _now();
    for (final photo in saved) {
      item.addPhoto(photo);
    }
    item.updatedAt = now;
    try {
      await _items.update(item);
    } catch (_) {
      for (final photo in saved) {
        item.removePhoto(photo.id);
      }
      await _deleteQuietly(saved);
      rethrow;
    }
    for (final request in open) {
      request.fulfill(now);
      await _photoRequests.update(request);
    }
    return item;
  }

  /// Removes one photo. A listed item keeps at least one (FR-8).
  Future<void> removePhoto(Item item, String photoId, {required String userId}) async {
    _checkEditable(item, userId);
    final photo = item.photos.where((p) => p.id == photoId).firstOrNull;
    if (photo == null) return;
    if (item.photos.length == 1) {
      throw const AppException('An item needs at least one photo.', kind: AppErrorKind.validation);
    }
    item
      ..removePhoto(photoId)
      ..updatedAt = _now();
    await _items.update(item);
    await _deleteQuietly([photo]);
  }

  /// Takes a listed item down (FR-11). It stays in the seller's History.
  Future<void> removeItem(Item item, {required String userId}) async {
    _checkEditable(item, userId);
    item.remove(_now());
    await _items.update(item);
  }

  /// Deletes a draft that was never published, with its photos.
  Future<void> discardDraft(Item item, {required String userId}) async {
    _checkOwner(item, userId);
    if (!item.isDraft) throw const AppException('Only drafts can be deleted.', kind: AppErrorKind.validation);
    await _items.delete(item.id);
    await _deleteQuietly(item.photos);
  }

  /// Reads one of [userId]'s own items for the seller's screens.
  ///
  /// Throws [AppException] if the item is gone, removed, or listed by someone else.
  Future<Item> getItem(String itemId, {required String userId}) async {
    final item = await _items.getById(itemId);
    if (item == null || item.status == ItemStatus.removed) {
      throw const AppException("We couldn't find this item.", kind: AppErrorKind.notFound);
    }
    _checkOwner(item, userId);
    return item;
  }

  /// Streams one item as it changes, or null once it is deleted.
  Stream<Item?> watchItem(String itemId) => _items.watchById(itemId);

  /// The seller's items for My items: drafts, unsold, and sold (FR-23).
  Stream<List<Item>> watchSelling(String userId) => _items.watchForSeller(userId);

  /// Streams the open requests for more photos of [item], oldest first (FR-12).
  Stream<List<PhotoRequest>> watchPhotoRequests(Item item) =>
      _photoRequests.watchOpenForItem(item.id, sellerId: item.sellerId);

  /// A buyer asks the seller for more photos (FR-12). One open request per
  /// buyer and item is enough, so a second ask returns the first.
  Future<PhotoRequest> requestMorePhotos(Item item, {required String buyerId, String? note}) async {
    if (item.sellerId == buyerId) {
      throw const AppException("You can't ask yourself for photos.", kind: AppErrorKind.validation);
    }
    if (!item.isAvailable()) {
      throw const AppException('This item is no longer available.', kind: AppErrorKind.validation);
    }
    final trimmed = note?.trim();
    if (trimmed != null && trimmed.length > PhotoRequest.maxNoteLength) {
      throw const AppException('Keep the note under ${PhotoRequest.maxNoteLength} characters.',
          kind: AppErrorKind.validation);
    }
    final request = PhotoRequest(
      id: '',
      itemId: item.id,
      sellerId: item.sellerId,
      buyerId: buyerId,
      note: (trimmed?.isEmpty ?? true) ? null : trimmed,
      createdAt: _now(),
    );
    final id = await _photoRequests.create(request);
    return PhotoRequest.fromMap(id, request.toMap());
  }

  /// Runs recognition, turning every failure into a failed draft so the
  /// seller can still continue by hand (US-3).
  Future<AiDraft> _recognize(Future<List<Uint8List>> Function() loadPhotos) async {
    try {
      final photos = await loadPhotos();
      return await _vision.recognizeItem(photos);
    } on AppException catch (e) {
      return AiDraft.failed(modelName: _vision.modelName, message: e.message, createdAt: _now());
    } catch (_) {
      return AiDraft.failed(
        modelName: _vision.modelName,
        message: OnDeviceVisionService.notRecognizedMessage,
        createdAt: _now(),
      );
    }
  }

  /// Uploads every photo. If any fails, the ones that worked are deleted and
  /// the error is thrown, so the seller can try again with all their photos.
  Future<List<Photo>> _uploadAll(
    List<LocalPhoto> photos,
    String addressId,
    String userId,
    PhotoKind kind, {
    required int firstOrder,
  }) async {
    final folder = listingPhotoFolder(addressId, userId);
    final results = await Future.wait([
      for (final (i, photo) in photos.indexed)
        _storage
            .upload(photo, folder: folder, uploadedBy: userId, kind: kind, order: firstOrder + i)
            .then<Object>((p) => p, onError: (Object e) => e),
    ]);
    final saved = results.whereType<Photo>().toList();
    final error = results.where((r) => r is! Photo).firstOrNull;
    if (error != null) {
      await _deleteQuietly(saved);
      throw error is AppException
          ? error
          : AppException("Your photos didn't upload. Check your connection and try again.",
              kind: AppErrorKind.network, cause: error);
    }
    return saved;
  }

  Future<void> _deleteQuietly(List<Photo> photos) async {
    for (final photo in photos) {
      try {
        await _storage.delete(photo.storagePath);
      } catch (_) {
        // A leftover file is harmless; the seller's action already succeeded or failed on its own.
      }
    }
  }

  static void _checkPhotoCount(int count) {
    if (count < 1) throw const AppException('Add at least one photo.', kind: AppErrorKind.validation);
    if (count > Item.maxPhotos) {
      throw const AppException('An item can have up to ${Item.maxPhotos} photos.', kind: AppErrorKind.validation);
    }
  }

  static void _checkOwner(Item item, String userId) {
    if (item.sellerId != userId) throw _notYours;
  }

  static void _checkEditable(Item item, String userId) {
    _checkOwner(item, userId);
    if (item.isLocked()) {
      throw const AppException("This item is sold, so it can't be changed.", kind: AppErrorKind.validation);
    }
    if (item.hasPendingDeal) {
      throw const AppException("You accepted a request, so this item can't change until that deal ends.",
          kind: AppErrorKind.validation);
    }
    if (!item.isEditable) {
      throw const AppException('This item is no longer listed.', kind: AppErrorKind.validation);
    }
  }

  /// Rules a listed item must always meet. Drafts can be incomplete.
  static void _checkDetails(Item item) {
    final message = switch (item.publishBlocker()) {
      PublishBlocker.noPhotos => 'Add at least one photo.',
      PublishBlocker.unconfirmedFields => 'Check each yellow field first.',
      PublishBlocker.noTitle => 'Add a title.',
      PublishBlocker.noCategory => 'Pick a category.',
      PublishBlocker.noOtherCategory => 'Say what kind of item it is.',
      PublishBlocker.noCondition => 'Pick a condition.',
      PublishBlocker.noPrice => 'Set a price or mark the item free.',
      null => null,
    };
    if (message != null) throw AppException(message, kind: AppErrorKind.validation);
    if (item.title.trim().length > Item.maxTitleLength) {
      throw const AppException('Keep the title under ${Item.maxTitleLength} characters.',
          kind: AppErrorKind.validation);
    }
    if (item.description.length > Item.maxDescriptionLength) {
      throw const AppException('Keep the description under ${Item.maxDescriptionLength} characters.',
          kind: AppErrorKind.validation);
    }
    if (item.otherCategory.trim().length > Item.maxOtherCategoryLength) {
      throw const AppException('Keep the kind of item under ${Item.maxOtherCategoryLength} characters.',
          kind: AppErrorKind.validation);
    }
  }
}
