import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/models/handoff.dart';
import '../../../data/models/item.dart';
import '../../../data/models/photo.dart';
import '../../../data/repositories/photo_picker.dart';
import '../../../services/listing_service.dart';

/// Which screen of the listing flow is showing (SRS Part 2 flowchart).
enum ListingStep {
  /// Loading the seller's move or a saved draft.
  loading,

  /// Taking or choosing up to five photos (FR-8).
  photos,

  /// Recognition couldn't name the item. Photos are saved (US-3).
  failed,

  /// Checking the AI draft, condition, and price (FR-9, FR-10).
  review,

  /// Published. Offer to list another item.
  published,

  /// The move or draft couldn't be loaded.
  unavailable,
}

/// State for adding one item: photos, the AI draft, review, and publish (US-3).
///
/// Start with [handoffId] for a new item, or [draftId] to finish a saved draft.
class ListingController extends ChangeNotifier {
  /// Starts loading the move [handoffId] or the draft [draftId] for the seller [userId].
  /// For a new item it also starts getting the drafting model ready.
  ListingController(
    this._service,
    this._picker, {
    required this.userId,
    this.handoffId,
    this.draftId,
  }) : _activeHandoffId = handoffId {
    // A new item will need a draft; get the model ready while photos are taken.
    if (handoffId != null) {
      _service.prepareDrafting();
      _modelPercent = _service.draftingPercent;
      _modelProgress = _service.draftingProgress.listen((percent) {
        _modelPercent = percent;
        if (!_disposed) notifyListeners();
      });
    }
    _load();
  }

  final ListingService _service;
  final PhotoPicker _picker;
  /// The signed-in seller.
  final String userId;
  /// The move a new item is listed under, or null when finishing a draft.
  final String? handoffId;
  /// The saved draft to finish, or null for a new item.
  final String? draftId;

  ListingStep _step = ListingStep.loading;
  Handoff? _handoff;

  /// The move new items go under: [handoffId], or the draft's move once it loads.
  String? _activeHandoffId;
  final List<LocalPhoto> _photos = [];
  Item? _item;
  bool _busy = false;
  AppException? _error;
  bool _disposed = false;
  int? _modelPercent;
  StreamSubscription<int?>? _modelProgress;

  /// How far the one-time download of the drafting model is, from 0 to 100,
  /// or null when nothing is downloading. Drafts made before it finishes have
  /// a title and category but no description.
  int? get modelDownloadPercent => _modelPercent;

  /// Which screen of the listing flow is showing.
  ListingStep get step => _step;
  /// Photos picked for a new item that are not uploaded yet.
  List<LocalPhoto> get photos => List.unmodifiable(_photos);
  /// The draft item, or null before the draft is made.
  Item? get item => _item;
  /// True while an action is running, for example uploading or publishing.
  bool get busy => _busy;
  /// What went wrong with the last action, or null.
  AppException? get error => _error;

  /// "242 Mission Hill Ave, Unit 2", for the header.
  String get placeLabel {
    final address = _handoff?.addressLabel ?? '';
    final unit = _handoff?.unitLabel ?? _item?.unitLabel ?? '';
    return [address, unit].where((p) => p.isNotEmpty).join(', ');
  }

  /// Photos still allowed on this item.
  int get photosLeft => Item.maxPhotos - (_item?.photos.length ?? _photos.length);

  /// Whether the seller can add another photo now.
  bool get canAddPhoto => photosLeft > 0 && !_busy;

  /// Whether "Next: review item" can run: there are photos, a move to list
  /// them under, and nothing is busy.
  bool get canDraft => _photos.isNotEmpty && _activeHandoffId != null && !_busy;

  /// How many AI-filled fields the seller still has to confirm (FR-9).
  int get unconfirmedCount => _item?.unconfirmedCount ?? 0;

  /// Whether the draft is ready to publish and nothing is busy.
  bool get canPublish => (_item?.canPublish() ?? false) && !_busy;

  /// Whether "Add another item" can start a new item under the same move.
  bool get canAddAnother => _activeHandoffId != null;

  /// The Publish button's label. It says what is missing, for example
  /// "Confirm 2 fields to publish" (FR-9).
  String get publishLabel => switch (_item?.publishBlocker()) {
        PublishBlocker.unconfirmedFields =>
          'Confirm $unconfirmedCount ${unconfirmedCount == 1 ? 'field' : 'fields'} to publish',
        PublishBlocker.noPhotos => 'Add a photo to publish',
        PublishBlocker.noTitle => 'Add a title to publish',
        PublishBlocker.noCategory => 'Pick a category to publish',
        PublishBlocker.noOtherCategory => 'Say what kind of item it is to publish',
        PublishBlocker.noCondition => 'Pick a condition to publish',
        PublishBlocker.noPrice => 'Set a price to publish',
        null => 'Publish item',
      };

  Future<void> _load() async {
    await _run(() async {
      if (draftId != null) {
        final item = await _service.getItem(draftId!, userId: userId);
        if (!item.isDraft) {
          throw const AppException('This item is already listed.', kind: AppErrorKind.validation);
        }
        _item = item;
        _activeHandoffId = item.sellerHandoffId;
        _step = _draftStep(item);
      } else if (handoffId != null) {
        _handoff = await _service.sellerHandoff(userId, handoffId!);
        _step = ListingStep.photos;
      } else {
        throw const AppException('Choose which move to list items for.', kind: AppErrorKind.validation);
      }
    }, onError: () => _step = ListingStep.unavailable);
  }

  /// Opens the camera or gallery and keeps what the seller picked (FR-8).
  Future<void> pickPhotos(PhotoSource source) async {
    if (!canAddPhoto) return;
    await _run(() async {
      final picked = await _picker.pick(source, limit: photosLeft);
      if (picked.isEmpty) return;
      if (_item == null) {
        _photos.addAll(picked.take(photosLeft));
      } else {
        // Adding to a saved draft from the review screen uploads straight away.
        _item = await _service.addPhotos(_item!, picked.take(photosLeft).toList(), userId: userId);
      }
    });
  }

  /// Removes the picked photo at [index] before it is uploaded.
  void removePhoto(int index) {
    if (_busy || index < 0 || index >= _photos.length) return;
    _photos.removeAt(index);
    _error = null;
    _notify();
  }

  /// "Next: review item": uploads the photos and drafts the listing (FR-9).
  /// On failure the photos stay here so the seller can try again (NFR-10).
  Future<void> createDraft() async {
    if (!canDraft) return;
    await _run(() async {
      final item = await _service.createDraft(userId: userId, handoffId: _activeHandoffId!, photos: List.of(_photos));
      _item = item;
      _photos.clear();
      _step = _draftStep(item);
    });
  }

  /// "Try again" after recognition failed.
  Future<void> retryRecognition() async {
    final item = _item;
    if (item == null || _busy) return;
    await _run(() async {
      _item = await _service.retryRecognition(item, userId: userId);
      _step = _draftStep(_item!);
    });
  }

  /// "Fill in by hand": skip the AI and enter every field.
  void fillByHand() {
    if (_item == null) return;
    _error = null;
    _step = ListingStep.review;
    _notify();
  }

  /// Applies one change from the review form, for example a confirmed field or a new price.
  void edit(void Function(Item item) change) {
    final item = _item;
    if (item == null || _busy) return;
    change(item);
    _error = null;
    _notify();
  }

  /// Publishes the draft so buyers can see it. On failure, [error] says why.
  Future<void> publish() async {
    final item = _item;
    if (item == null || !canPublish) return;
    await _run(() async {
      _item = await _service.publish(item, userId: userId);
      _step = ListingStep.published;
    });
  }

  /// Keeps the unfinished draft so the seller can come back to it from My items.
  Future<bool> saveDraft() async {
    final item = _item;
    if (item == null) return true;
    return _run(() => _service.saveDraft(item, userId: userId));
  }

  /// Deletes the unfinished draft and its photos.
  Future<bool> discardDraft() async {
    final item = _item;
    if (item == null) return true;
    return _run(() => _service.discardDraft(item, userId: userId));
  }

  /// "Add another item": start over with the same move.
  void startAnother() {
    if (!canAddAnother) return;
    _item = null;
    _photos.clear();
    _error = null;
    _step = ListingStep.photos;
    _notify();
  }

  /// Whether leaving now would lose anything: picked photos or an unpublished draft.
  bool get hasUnsavedWork => _photos.isNotEmpty || (_item?.isDraft ?? false);

  static ListingStep _draftStep(Item item) =>
      (item.aiDraft?.recognitionFailed ?? false) ? ListingStep.failed : ListingStep.review;

  /// Runs [action] with a busy flag and turns errors into a message. Returns true on success.
  Future<bool> _run(Future<void> Function() action, {VoidCallback? onError}) async {
    _busy = true;
    _error = null;
    _notify();
    try {
      await action();
      return true;
    } on AppException catch (e) {
      _error = e;
      onError?.call();
      return false;
    } catch (e) {
      _error = AppException(AppException.generic.message, cause: e);
      onError?.call();
      return false;
    } finally {
      _busy = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_modelProgress?.cancel());
    super.dispose();
  }
}
