import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/models/deal.dart';
import '../../../data/models/item.dart';
import '../../../data/models/request.dart';
import '../../../data/models/request_sort.dart';
import '../../../services/deal_service.dart';
import '../../../services/listing_service.dart';
import '../../../services/profile_service.dart';
import '../../../services/request_service.dart';

/// State for the seller's Requests page for one item (wireframe 07): every
/// request with name, unit, and amount; counter and accept; the accepted
/// deal and who is next in line; and the sort (FR-16 to FR-20, FR-42).
class RequestsController extends ChangeNotifier {
  /// Starts watching the item [itemId] and its requests for the seller
  /// [sellerId]. [savedSort] is the sort saved on the profile, or null.
  RequestsController(
    this._requests,
    this._deals,
    this._listings,
    this._profile, {
    required this.itemId,
    required this.sellerId,
    required this.sellerName,
    RequestSort? savedSort,
  })  : _sort = savedSort ?? RequestSort.standard,
        _remember = savedSort != null {
    _itemSub = _listings.watchItem(itemId).listen(_onItem, onError: _fail);
    _requestSub = _requests.watchForItem(itemId, sellerId: sellerId).listen((list) {
      _all = list;
      _requestsLoaded = true;
      _notify();
    }, onError: _fail);
  }

  final RequestService _requests;
  final DealService _deals;
  final ListingService _listings;
  final ProfileService _profile;
  /// The item the requests are for.
  final String itemId;
  /// The signed-in seller.
  final String sellerId;
  /// The seller's name, saved on the deal when a request is accepted.
  final String sellerName;

  late final StreamSubscription<Item?> _itemSub;
  late final StreamSubscription<List<Request>> _requestSub;
  StreamSubscription<Deal?>? _dealSub;
  String? _watchedDealId;
  final Set<String> _timeoutTried = {};

  Item? _item;
  Deal? _deal;
  List<Request> _all = const [];
  bool _itemLoaded = false;
  bool _requestsLoaded = false;
  RequestSort _sort;
  bool _remember;
  bool _busy = false;
  AppException? _error;
  bool _disposed = false;

  /// The latest copy of the item, or null before it loads.
  Item? get item => _item;

  /// The live deal on this item, if a request was accepted.
  Deal? get deal => (_deal?.isLive ?? false) ? _deal : null;
  /// True until the item and its requests have loaded, unless there is an error.
  bool get loading => !(_itemLoaded && _requestsLoaded) && _error == null;
  /// True while an action is being sent.
  bool get busy => _busy;
  /// What went wrong with the last action or with loading, or null.
  AppException? get error => _error;
  /// The current sort for the requests.
  RequestSort get sort => _sort;
  /// Whether the current sort is saved on the seller's profile (FR-17).
  bool get remember => _remember;
  /// The current time, from the deal service.
  DateTime now() => _deals.now();

  /// Requests the seller can counter or accept, in the chosen order (FR-16, FR-17).
  List<Request> get pending => _sort.apply(_all.where((r) => r.isPending));

  /// The request behind the live deal.
  Request? get accepted {
    final d = deal;
    if (d == null) return null;
    return _all.where((r) => r.id == d.requestId).firstOrNull;
  }

  /// Waiting in line behind the accepted request, next first (FR-19).
  List<Request> get nextInLine => RequestService.nextInLine(_all);

  /// The seller can accept only while the item is listed and has no live deal.
  bool get canAccept => (_item?.isAvailable() ?? false) && deal == null && !_busy;

  /// How many requests are still in play: waiting, in line, or in the live deal.
  int get activeCount => _all.where((r) => r.isActive()).length;

  void _onItem(Item? item) {
    _item = item;
    _itemLoaded = true;
    final dealId = item?.dealId;
    if (dealId != _watchedDealId) {
      _watchedDealId = dealId;
      _dealSub?.cancel();
      _deal = null;
      if (dealId != null) {
        _dealSub = _deals.watchDeal(dealId).listen(_onDeal, onError: _fail);
      }
    }
    _notify();
  }

  void _onDeal(Deal? deal) {
    _deal = deal;
    _notify();
    // Nobody confirmed in time: end it now so the seller can pick again (FR-20).
    if (deal != null && deal.isOverdue(now()) && _timeoutTried.add(deal.id)) {
      unawaited(_run(() => _deals.timeOutIfOverdue(deal, userId: sellerId)));
    }
  }

  /// Applies a new sort, and remembers it for next time if asked (FR-17).
  Future<void> setSort(RequestSort sort, {required bool remember}) async {
    final changedMemory = remember != _remember || (remember && sort != _sort);
    _sort = sort;
    _remember = remember;
    _notify();
    if (changedMemory) {
      try {
        await _profile.saveRequestSort(sellerId, remember ? sort : null);
      } catch (_) {
        // The sort still applies now; it just won't be remembered.
      }
    }
  }

  /// Proposes a different price (FR-16).
  Future<bool> counter(Request request, int amountCents, String? message) =>
      _run(() => _requests.counter(request, sellerId: sellerId, amountCents: amountCents, message: message));

  /// Accepts one request and asks for an advance (FR-18, FR-21).
  Future<bool> accept(Request request, int advanceCents) => _run(() async {
        _deal = await _requests.accept(request, sellerId: sellerId, sellerName: sellerName, advanceCents: advanceCents);
      });

  /// Ends the live deal; the item reopens unless it has expired (FR-42).
  Future<bool> cancelDeal(String? reason) {
    final d = deal;
    if (d == null) return Future.value(false);
    return _run(() => _deals.cancel(d, userId: sellerId, reason: reason));
  }

  /// Clears [error], for example after it has been shown.
  void clearError() {
    _error = null;
    _notify();
  }

  Future<bool> _run(Future<void> Function() action) async {
    if (_busy) return false;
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

  void _fail(Object e) {
    _error = e is AppException
        ? e
        : AppException("We couldn't load the requests. Check your connection.", kind: AppErrorKind.network, cause: e);
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _itemSub.cancel();
    _requestSub.cancel();
    _dealSub?.cancel();
    super.dispose();
  }
}
