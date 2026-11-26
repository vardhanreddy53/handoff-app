import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/models/handoff.dart';
import '../../../data/models/item.dart';
import '../../../data/models/request.dart';
import '../../../services/address_service.dart';
import '../../../services/listing_service.dart';
import '../../../services/request_service.dart';

/// State for My items (FR-23). Selling: the seller's drafts, unsold items
/// with their requests and who is next in line (FR-19), and sold items, plus
/// which moves they can list under. Buying: the buyer's requests still in
/// play; bought items with balances are added in Sprint 4.
class MyItemsController extends ChangeNotifier {
  MyItemsController(this._listings, this._addresses, this._requests, {required this.userId, DateTime Function()? clock})
      : _now = clock ?? (() => DateTime.now().toUtc()) {
    _listen();
  }

  final ListingService _listings;
  final AddressService _addresses;
  final RequestService _requests;
  final String userId;
  final DateTime Function() _now;

  StreamSubscription<List<Item>>? _itemSub;
  StreamSubscription<List<Handoff>>? _handoffSub;
  StreamSubscription<List<Request>>? _receivedSub;
  StreamSubscription<List<Request>>? _sentSub;
  List<Request> _received = const [];
  List<Request> _sent = const [];
  List<Item> _items = const [];
  List<Handoff> _handoffs = const [];
  bool _itemsLoaded = false;
  bool _handoffsLoaded = false;
  AppException? _error;
  bool _disposed = false;

  bool get loading => !(_itemsLoaded && _handoffsLoaded) && _error == null;
  AppException? get error => _error;

  /// Active moves out. New items are listed under one of these.
  List<Handoff> get sellingHandoffs => _handoffs.where((h) => h.isMovingOut).toList();

  bool get isBuying => _handoffs.any((h) => !h.isMovingOut);

  /// Which list to show first: Selling for someone who is only moving out.
  bool get startOnSelling => sellingHandoffs.isNotEmpty && !isBuying;

  /// Moves out whose time hasn't passed, so items can still be listed.
  List<Handoff> get listableHandoffs => sellingHandoffs.where((h) => _now().isBefore(h.moveDate)).toList();

  List<Item> get drafts => _items.where((i) => i.isDraft).toList();

  /// Listed and not sold yet, including items waiting on a buyer.
  List<Item> get unsold => _items
      .where((i) => const {ItemStatus.available, ItemStatus.accepted, ItemStatus.advancePending}.contains(i.status))
      .toList();

  List<Item> get sold => _items.where((i) => i.isLocked()).toList();

  List<Item> get expired => _items.where((i) => i.status == ItemStatus.expired || i.status == ItemStatus.hidden).toList();

  /// Requests still in play on [item]: waiting, in line, or accepted (FR-23).
  int requestCount(Item item) => _received.where((r) => r.itemId == item.id && r.isActive()).length;

  /// The first request waiting in line behind an accepted one (FR-19).
  Request? nextInLine(Item item) => RequestService.nextInLine(_received.where((r) => r.itemId == item.id)).firstOrNull;

  /// The buyer of the accepted request on [item].
  Request? acceptedRequest(Item item) =>
      _received.where((r) => r.id == item.acceptedRequestId && r.itemId == item.id).firstOrNull;

  /// The user's own requests still in play, newest first, for Buying.
  List<Request> get myRequests => _sent;

  /// The soonest move-out with unsold items within 3 days, for the expiry
  /// banner (FR-25). Null when nothing is about to expire.
  ({int count, int days})? get expiryWarning {
    final now = _now();
    for (final handoff in sellingHandoffs) {
      final days = handoff.daysUntilMove(now);
      if (days < 0 || days > 3) continue;
      final count = unsold.where((i) => i.sellerHandoffId == handoff.id).length;
      if (count > 0) return (count: count, days: days);
    }
    return null;
  }

  void retry() {
    _error = null;
    _itemsLoaded = false;
    _handoffsLoaded = false;
    _notify();
    _listen();
  }

  void _listen() {
    _itemSub?.cancel();
    _handoffSub?.cancel();
    _receivedSub?.cancel();
    _sentSub?.cancel();
    // Request lists are extras: if they fail, My items still shows the items.
    _receivedSub = _requests.watchForSeller(userId).listen((list) {
      _received = list;
      _notify();
    }, onError: (Object _) {});
    _sentSub = _requests.watchActiveForBuyer(userId).listen((list) {
      _sent = list;
      _notify();
    }, onError: (Object _) {});
    _itemSub = _listings.watchSelling(userId).listen((items) {
      _items = items;
      _itemsLoaded = true;
      _notify();
    }, onError: _fail);
    _handoffSub = _addresses.watchHandoffs(userId).listen((handoffs) {
      _handoffs = handoffs;
      _handoffsLoaded = true;
      _notify();
    }, onError: _fail);
  }

  void _fail(Object e) {
    _error = e is AppException
        ? e
        : AppException("We couldn't load your items. Check your connection.", kind: AppErrorKind.network, cause: e);
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _itemSub?.cancel();
    _handoffSub?.cancel();
    _receivedSub?.cancel();
    _sentSub?.cancel();
    super.dispose();
  }
}
