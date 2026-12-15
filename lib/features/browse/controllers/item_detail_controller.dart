import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/models/item.dart';
import '../../../data/models/report.dart';
import '../../../data/models/user.dart';
import '../../../services/browse_service.dart';
import '../../../services/listing_service.dart';
import '../../../services/report_service.dart';

/// One item a buyer is looking at (wireframe 06, FR-14), kept live so a price
/// change or a sale shows right away, plus asking for more photos (FR-12) and
/// reporting the listing (FR-31).
class ItemDetailController extends ChangeNotifier {
  /// Starts watching the item with [itemId] for the buyer [userId].
  ItemDetailController(this._browse, this._listing, this._reports, {required this.itemId, required this.userId}) {
    _subscription = _browse.watchItem(itemId).listen(_onItem, onError: _onError);
  }

  final BrowseService _browse;
  final ListingService _listing;
  final ReportService _reports;
  /// The item being shown.
  final String itemId;
  /// The signed-in user looking at the item.
  final String userId;

  late final StreamSubscription<Item?> _subscription;
  bool _disposed = false;

  Item? _item;
  PublicProfile? _seller;
  bool _loading = true;
  bool _gone = false;
  bool _asking = false;
  bool _askedForPhotos = false;
  bool _reporting = false;
  AppException? _error;

  /// The latest copy of the item, or null before it loads.
  Item? get item => _item;
  /// The seller's public profile, or null if it couldn't be loaded.
  PublicProfile? get seller => _seller;
  /// True until the item first loads.
  bool get loading => _loading;

  /// The item was sold, removed, or expired while the buyer was looking, or
  /// it is held for someone else.
  bool get gone => _gone;

  /// The seller accepted this buyer's request, so the item is held for them
  /// (or sold to them). Browse no longer lists it, but they still see it (FR-18).
  bool get heldForMe {
    final item = _item;
    return item != null && item.acceptedBuyerId == userId && !item.isAvailable();
  }
  /// True while the request for more photos is being sent.
  bool get asking => _asking;
  /// True once the buyer has asked for more photos on this screen.
  bool get askedForPhotos => _askedForPhotos;
  /// True while the report is being sent.
  bool get reporting => _reporting;

  /// A listing can be reported while it is listed, by anyone but its seller (FR-31).
  bool get canReport => !isOwnListing && (_item?.isAvailable() ?? false);
  /// What went wrong with the last action, or null.
  AppException? get error => _error;

  /// Whether the signed-in user is the seller of this item.
  bool get isOwnListing => _item?.sellerId == userId;

  /// Asks the seller for more photos, with an optional note (FR-12).
  Future<bool> askForMorePhotos({String? note}) async {
    final item = _item;
    if (item == null || _asking) return false;
    _asking = true;
    _error = null;
    _notify();
    try {
      await _listing.requestMorePhotos(item, buyerId: userId, note: note);
      _askedForPhotos = true;
      return true;
    } on AppException catch (e) {
      _error = e;
      return false;
    } catch (e) {
      _error = AppException(AppException.generic.message, cause: e);
      return false;
    } finally {
      _asking = false;
      _notify();
    }
  }

  /// Reports the listing, which hides it until it is reviewed (FR-31).
  /// Returns false and sets [error] if it couldn't be sent.
  Future<bool> report(ReportReason reason, {String? details}) async {
    final item = _item;
    if (item == null || _reporting) return false;
    _reporting = true;
    _error = null;
    _notify();
    try {
      await _reports.reportListing(item, reporterId: userId, reason: reason, details: details);
      return true;
    } on AppException catch (e) {
      _error = e;
      return false;
    } catch (e) {
      _error = AppException(AppException.generic.message, cause: e);
      return false;
    } finally {
      _reporting = false;
      _notify();
    }
  }

  /// Clears [error], for example after it has been shown.
  void clearError() {
    if (_error == null) return;
    _error = null;
    _notify();
  }

  Future<void> _onItem(Item? item) async {
    _loading = false;
    final heldForMe = item != null && item.acceptedBuyerId == userId && !item.isAvailable();
    if (item == null || (!heldForMe && (!item.isAvailable() || item.isExpired(_browse.now())))) {
      _gone = true;
      _notify();
      return;
    }
    _gone = false;
    final sellerChanged = _item?.sellerId != item.sellerId;
    _item = item;
    _notify();
    if (sellerChanged) {
      try {
        _seller = await _browse.seller(item.sellerId);
      } catch (_) {
        _seller = null; // The page still works without the seller's name.
      }
      _notify();
    }
  }

  /// A read the rules refuse means the item isn't available to this buyer any more.
  void _onError(Object e) {
    _loading = false;
    _gone = true;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription.cancel();
    super.dispose();
  }
}
