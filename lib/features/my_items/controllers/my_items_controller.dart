import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/models/balance_payment.dart';
import '../../../data/models/deal.dart';
import '../../../data/models/handoff.dart';
import '../../../data/models/item.dart';
import '../../../data/models/request.dart';
import '../../../services/address_service.dart';
import '../../../services/deal_service.dart';
import '../../../services/listing_service.dart';
import '../../../services/payment_service.dart';
import '../../../services/request_service.dart';

/// State for My items (FR-23). Selling: the seller's drafts, unsold items
/// with their requests and who is next in line (FR-19), and sold items, plus
/// which moves they can list under. Buying: items bought, grouped by seller
/// and unit with the advance and the balance due, and requests still in play.
class MyItemsController extends ChangeNotifier {
  /// Creates the state for [userId] and watches their items, moves, requests,
  /// deals, and balances live. [clock] lets tests fix "now".
  MyItemsController(
    this._listings,
    this._addresses,
    this._requests,
    this._deals,
    this._payments, {
    required this.userId,
    DateTime Function()? clock,
  }) : _now = clock ?? (() => DateTime.now().toUtc()) {
    _listen();
  }

  final ListingService _listings;
  final AddressService _addresses;
  final RequestService _requests;
  final DealService _deals;
  final PaymentService _payments;
  /// The signed-in user.
  final String userId;
  final DateTime Function() _now;

  StreamSubscription<List<Item>>? _itemSub;
  StreamSubscription<List<Handoff>>? _handoffSub;
  StreamSubscription<List<Request>>? _receivedSub;
  StreamSubscription<List<Request>>? _sentSub;
  StreamSubscription<List<Deal>>? _buyingSub;
  StreamSubscription<List<BalancePayment>>? _owedSub;
  List<Deal> _buying = const [];
  List<BalancePayment> _owed = const [];
  List<Request> _received = const [];
  List<Request> _sent = const [];
  List<Item> _items = const [];
  List<Handoff> _handoffs = const [];
  bool _itemsLoaded = false;
  bool _handoffsLoaded = false;
  AppException? _error;
  bool _disposed = false;

  /// True until the items and moves first load, unless an error comes first.
  bool get loading => !(_itemsLoaded && _handoffsLoaded) && _error == null;
  /// The problem loading the items or moves, or null.
  AppException? get error => _error;

  /// Active moves out. New items are listed under one of these.
  List<Handoff> get sellingHandoffs => _handoffs.where((h) => h.isMovingOut).toList();

  /// True when the user has an active move-in.
  bool get isBuying => _handoffs.any((h) => !h.isMovingOut);

  /// Which list to show first: Selling for someone who is only moving out.
  bool get startOnSelling => sellingHandoffs.isNotEmpty && !isBuying;

  /// Moves out whose time hasn't passed, so items can still be listed.
  List<Handoff> get listableHandoffs => sellingHandoffs.where((h) => _now().isBefore(h.moveDate)).toList();

  /// Items with photos that are not published yet.
  List<Item> get drafts => _items.where((i) => i.isDraft).toList();

  /// Listed and not sold yet, including items waiting on a buyer.
  List<Item> get unsold => _items
      .where((i) => const {ItemStatus.available, ItemStatus.accepted, ItemStatus.advancePending}.contains(i.status))
      .toList();

  /// Sold items, including checked and completed ones.
  List<Item> get sold => _items.where((i) => i.isLocked()).toList();

  /// Items that expired unsold at move-out, or are hidden after a report.
  List<Item> get expired => _items.where((i) => i.status == ItemStatus.expired || i.status == ItemStatus.hidden).toList();

  /// Requests still in play on [item]: waiting, in line, or accepted (FR-23).
  int requestCount(Item item) => _received.where((r) => r.itemId == item.id && r.isActive()).length;

  /// The first request waiting in line behind an accepted one (FR-19).
  Request? nextInLine(Item item) => RequestService.nextInLine(_received.where((r) => r.itemId == item.id)).firstOrNull;

  /// The buyer of the accepted request on [item].
  Request? acceptedRequest(Item item) =>
      _received.where((r) => r.id == item.acceptedRequestId && r.itemId == item.id).firstOrNull;

  /// The user's own requests still waiting on a seller or on them, newest
  /// first. Confirmed ones are shown as bought items instead.
  List<Request> get myRequests => _sent.where((r) => r.status != RequestStatus.confirmed).toList();

  /// What the user is buying: the advance is sent, or the item is theirs (FR-23).
  List<Deal> get bought => _buying
      .where((d) => const {DealStatus.advancePending, DealStatus.sold, DealStatus.checked}.contains(d.status))
      .toList();

  /// Bought items grouped by seller and unit, items in the user's own unit
  /// first, as on wireframe 09.
  List<({String sellerName, String unitLabel, bool isSameUnit, List<Deal> deals})> get boughtBySeller {
    final groups = <String, List<Deal>>{};
    for (final d in bought) {
      groups.putIfAbsent('${d.sellerId}|${d.isSameUnit}', () => []).add(d);
    }
    final list = [
      for (final deals in groups.values)
        (
          sellerName: deals.first.sellerName,
          unitLabel: deals.first.sellerUnitLabel,
          isSameUnit: deals.first.isSameUnit,
          deals: deals,
        ),
    ]..sort((a, b) => a.isSameUnit == b.isSameUnit ? a.sellerName.compareTo(b.sellerName) : (a.isSameUnit ? -1 : 1));
    return list;
  }

  /// The moving-in handoff to check at move-in: the one with items that are yours (FR-26).
  String? get moveInHandoffId {
    for (final d in bought) {
      if (d.status == DealStatus.sold || d.status == DealStatus.checked) return d.buyerHandoffId;
    }
    return null;
  }

  /// Every bought item is checked, so what's left is paying (FR-28).
  bool get moveInChecked =>
      bought.isNotEmpty && bought.every((d) => d.status == DealStatus.checked || d.status == DealStatus.advancePending) &&
      bought.any((d) => d.status == DealStatus.checked);

  /// The balance a buyer owes this seller that covers [item], if checked (FR-28).
  BalancePayment? owedFor(Item item) =>
      _owed.where((p) => item.dealId != null && p.dealIds.contains(item.dealId)).firstOrNull;

  /// Everything still owed at move-in: each price minus its advance (FR-23).
  int get totalDueCents => bought.fold(0, (sum, d) => sum + d.balanceCents());

  /// How many sellers the user is buying from.
  int get sellerCount => bought.map((d) => d.sellerId).toSet().length;

  /// The soonest move-in, when the balance is due.
  DateTime? get moveInDate {
    final dates = _handoffs.where((h) => !h.isMovingOut).map((h) => h.moveDate).toList()..sort();
    return dates.isEmpty ? null : dates.first;
  }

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

  /// Starts listening again after an error.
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
    _buyingSub?.cancel();
    _owedSub?.cancel();
    _owedSub = _payments.watchForSeller(userId).listen((list) {
      _owed = list;
      _notify();
    }, onError: (Object _) {});
    _buyingSub = _deals.watchBuying(userId).listen((list) {
      _buying = list;
      _notify();
    }, onError: (Object _) {});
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
    _buyingSub?.cancel();
    _owedSub?.cancel();
    super.dispose();
  }
}
