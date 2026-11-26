import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/models/item.dart';
import '../../../data/models/photo_request.dart';
import '../../../data/repositories/photo_picker.dart';
import '../../../services/listing_service.dart';

/// State for the seller's page for one listed item: edit, reprice, photos,
/// photo requests, and remove (FR-11, FR-12).
///
/// Edits go to a copy of the item, so live updates don't overwrite what the
/// seller is typing, and nothing is saved until "Save changes".
class ManageItemController extends ChangeNotifier {
  ManageItemController(this._service, this._picker, {required this.itemId, required this.userId}) {
    _listen();
  }

  final ListingService _service;
  final PhotoPicker _picker;
  final String itemId;
  final String userId;

  StreamSubscription<Item?>? _itemSub;
  StreamSubscription<List<PhotoRequest>>? _requestSub;
  Item? _saved;
  Item? _editing;
  bool _dirty = false;
  bool _loading = true;
  bool _busy = false;
  bool _removed = false;
  AppException? _error;
  List<PhotoRequest> _photoRequests = const [];
  bool _disposed = false;

  /// The item with the seller's unsaved edits.
  Item? get item => _editing;
  bool get loading => _loading;
  bool get busy => _busy;
  bool get dirty => _dirty;

  /// True once the item was removed, so the screen can close.
  bool get removed => _removed;
  AppException? get error => _error;

  /// Open "more photos" requests from buyers, shown at the top (FR-12).
  List<PhotoRequest> get photoRequests => _photoRequests;

  bool get canEdit => (_editing?.isEditable ?? false) && !_busy;

  bool get canSave => canEdit && _dirty && (_editing?.canPublish() ?? false);

  bool get canAddPhoto => canEdit && (_editing?.photos.length ?? Item.maxPhotos) < Item.maxPhotos;

  bool get canRemovePhoto => canEdit && (_editing?.photos.length ?? 0) > 1;

  void _listen() {
    _itemSub = _service.watchItem(itemId).listen(
      (item) {
        _loading = false;
        if (item == null || item.status == ItemStatus.removed) {
          _saved = null;
          _editing = null;
          _error ??= const AppException("We couldn't find this item.", kind: AppErrorKind.notFound);
        } else {
          _saved = item;
          if (!_dirty || _editing == null) {
            _editing = item.copy();
          } else {
            // Photos and the expiry are saved on their own, so keep them in step with the unsaved edits.
            _editing!.photos
              ..clear()
              ..addAll(item.copy().photos);
            _editing!.expiresAt = item.expiresAt;
          }
          if (_requestSub == null && item.sellerId == userId) {
            _requestSub = _service.watchPhotoRequests(item).listen((requests) {
              _photoRequests = requests;
              _notify();
            }, onError: (Object _) {});
          }
        }
        _notify();
      },
      onError: (Object e) {
        _loading = false;
        _error = e is AppException
            ? e
            : AppException("We couldn't load this item. Check your connection.", kind: AppErrorKind.network, cause: e);
        _notify();
      },
    );
  }

  /// Applies one change from the form. Saved with [save].
  void edit(void Function(Item item) change) {
    final item = _editing;
    if (item == null || !canEdit) return;
    change(item);
    _dirty = true;
    _error = null;
    _notify();
  }

  /// Puts back the saved values.
  void discardChanges() {
    if (_saved != null) _editing = _saved!.copy();
    _dirty = false;
    _error = null;
    _notify();
  }

  Future<bool> save() async {
    final item = _editing;
    if (item == null || !canSave) return false;
    final ok = await _run(() => _service.saveChanges(item, userId: userId));
    if (ok) _dirty = false;
    _notify();
    return ok;
  }

  /// Adds photos to the saved item. Answers open photo requests (FR-12).
  Future<void> addPhotos(PhotoSource source) async {
    final saved = _saved;
    if (saved == null || !canAddPhoto) return;
    await _run(() async {
      final picked = await _picker.pick(source, limit: Item.maxPhotos - saved.photos.length);
      if (picked.isEmpty) return;
      await _service.addPhotos(saved.copy(), picked, userId: userId);
    });
  }

  Future<void> removePhoto(String photoId) async {
    final saved = _saved;
    if (saved == null || !canRemovePhoto) return;
    await _run(() => _service.removePhoto(saved.copy(), photoId, userId: userId));
  }

  /// Takes the listing down (FR-11).
  Future<bool> remove() async {
    final saved = _saved;
    if (saved == null || !canEdit) return false;
    final ok = await _run(() => _service.removeItem(saved.copy(), userId: userId));
    if (ok) _removed = true;
    _notify();
    return ok;
  }

  Future<bool> _run(Future<void> Function() action) async {
    _busy = true;
    _error = null;
    _notify();
    try {
      await action();
      return true;
    } on AppException catch (e) {
      _error = e;
      return false;
    } catch (e) {
      _error = AppException(AppException.generic.message, cause: e);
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
    _itemSub?.cancel();
    _requestSub?.cancel();
    super.dispose();
  }
}
