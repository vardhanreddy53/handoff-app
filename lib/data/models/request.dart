// Model: Request, RequestType, RequestStatus. Buy or offer a price (FR-15, FR-16, FR-18).

import '../../core/constants/app_constants.dart';
import 'offer.dart';

/// What kind of request a buyer sends (FR-15).
enum RequestType {
  /// "Buy for $40": the listed price. "Ask for it" on a free item.
  buy,

  /// "Offer a price": a different amount.
  offer;

  /// The type stored as [name]. Unknown values read as [buy].
  static RequestType fromName(String? name) => name == offer.name ? offer : buy;
}

/// Guide Section 6, request states.
enum RequestStatus {
  /// Sent and waiting. No timer.
  open,

  /// The seller proposed a different price. The buyer accepts it, offers again, or withdraws.
  countered,

  /// The seller chose this request. The buyer has until the deal's deadline to confirm.
  accepted,

  /// The buyer confirmed: marked the advance sent, or confirmed a $0 advance.
  confirmed,

  /// Another request was accepted; this one waits in line (FR-18, FR-19).
  queued,
  /// The buyer passed on the accepted deal (FR-20).
  passed,
  /// The buyer didn't confirm before the deadline (FR-20).
  timedOut,

  /// The buyer or the seller cancelled the deal after acceptance (FR-42).
  cancelled,

  /// The buyer cancelled the request before it was accepted.
  withdrawn,

  /// The item was sold to someone else or expired.
  closed;

  /// The status stored as [name]. Unknown values read as [open].
  static RequestStatus fromName(String? name) => values.firstWhere((s) => s.name == name, orElse: () => open);
}

/// A buyer's interest in one item (FR-15). Stored in `requests/{id}`.
///
/// [buyerName], [buyerUnitLabel], and [buyerMoveDate] are copied when the
/// request is sent, so the seller's list needs no extra reads (FR-16), and
/// [itemTitle] and [itemPhotoUrl] so the buyer's list doesn't either. The
/// seller never sees the buyer's phone or email.
class Request {
  /// Creates a request. [offers] must start with the buyer's first price.
  Request({
    required this.id,
    required this.itemId,
    required this.sellerId,
    required this.buyerId,
    required this.buyerHandoffId,
    required this.buyerUnitId,
    required this.isSameUnit,
    required this.type,
    required List<Offer> offers,
    required this.createdAt,
    DateTime? updatedAt,
    this.buyerName = '',
    this.buyerUnitLabel = '',
    this.buyerMoveDate,
    this.itemTitle = '',
    this.itemPhotoUrl,
    this.status = RequestStatus.open,
    this.queuePosition,
    this.dealId,
    this.acceptedAt,
    this.confirmBy,
    this.closedAt,
  })  : assert(offers.isNotEmpty, 'A request starts with the buyer offer'),
        offers = List.of(offers),
        updatedAt = updatedAt ?? createdAt;

  /// The buyer has this long to confirm after acceptance, or until the seller's move-out if sooner (FR-20).
  static const Duration confirmWindow = AppConstants.confirmationWindow;
  /// The longest message on a request, counter, or cancellation, in characters.
  static const int maxMessageLength = 200;

  /// The document id in `requests`.
  final String id;
  /// The item the buyer wants.
  final String itemId;
  /// The seller's user id.
  final String sellerId;
  /// The buyer's user id.
  final String buyerId;
  /// The buyer's moving-in handoff this request belongs to.
  final String buyerHandoffId;
  /// The unit the buyer is moving into.
  final String buyerUnitId;
  /// The buyer's name, shown to the seller.
  final String buyerName;
  /// The buyer's unit, for example "Unit 2".
  final String buyerUnitLabel;

  /// When the buyer moves in, shown as "Moving into Unit 2, Sep 1".
  final DateTime? buyerMoveDate;
  /// The item's title, shown in the buyer's list.
  final String itemTitle;
  /// The item's photo for the buyer's list. Null when there is none.
  final String? itemPhotoUrl;

  /// The buyer is moving into the seller's own unit, so the item stays in place.
  final bool isSameUnit;
  /// Buy at the listed price, or offer a different one.
  final RequestType type;
  /// Where the request stands.
  RequestStatus status;

  /// The full price history, oldest first.
  final List<Offer> offers;

  /// 1 for next in line. Set while [status] is queued (FR-19).
  int? queuePosition;

  /// The accepted deal this request is part of, or is waiting in line behind.
  String? dealId;
  /// When the buyer sent the request, in UTC.
  final DateTime createdAt;
  /// When the request last changed, in UTC.
  DateTime updatedAt;
  /// When the seller accepted it. Null until then.
  DateTime? acceptedAt;
  /// The deadline for the buyer to confirm. Null until accepted.
  DateTime? confirmBy;
  /// When the request ended for good. Null while it is still in play.
  DateTime? closedAt;

  /// The newest price in the history.
  Offer latestOffer() => offers.last;

  /// The price on the table now, in cents.
  int currentAmountCents() => latestOffer().amountCents;

  /// The buyer's first message, sent with the request.
  String? get message => offers.first.message;

  /// The seller can counter or accept it (FR-16, FR-18).
  bool get isPending => status == RequestStatus.open || status == RequestStatus.countered;

  /// Still in play: waiting, in line, or part of a live deal.
  bool isActive() => const {
        RequestStatus.open,
        RequestStatus.countered,
        RequestStatus.queued,
        RequestStatus.accepted,
        RequestStatus.confirmed,
      }.contains(status);

  /// The buyer can take it back before it is accepted.
  bool get canWithdraw => isPending || status == RequestStatus.queued;

  /// The request is accepted and the buyer can still confirm at [now].
  bool isConfirmWindowOpen(DateTime now) =>
      status == RequestStatus.accepted && confirmBy != null && now.isBefore(confirmBy!);

  /// The seller proposes a different price (FR-16).
  void counter(int amountCents, String? message, DateTime now) {
    _check(isPending, 'counter');
    offers.add(Offer(from: OfferParty.seller, amountCents: amountCents, message: message, createdAt: now));
    _set(RequestStatus.countered, now);
  }

  /// The buyer takes the seller's counter price.
  void acceptCounter(DateTime now) {
    _check(status == RequestStatus.countered, 'accept a counter on');
    offers.add(Offer(from: OfferParty.buyer, amountCents: currentAmountCents(), createdAt: now));
    _set(RequestStatus.open, now);
  }

  /// The buyer answers a counter with a new price.
  void reoffer(int amountCents, String? message, DateTime now) {
    _check(status == RequestStatus.countered, 'offer again on');
    offers.add(Offer(from: OfferParty.buyer, amountCents: amountCents, message: message, createdAt: now));
    _set(RequestStatus.open, now);
  }

  /// The seller chose this request (FR-18).
  void accept({required String dealId, required DateTime confirmBy, required DateTime now}) {
    _check(status == RequestStatus.open, 'accept');
    this.dealId = dealId;
    this.confirmBy = confirmBy;
    acceptedAt = now;
    queuePosition = null;
    _set(RequestStatus.accepted, now);
  }

  /// Another request was accepted; wait in line behind [dealId] (FR-18).
  void queue(int position, String dealId, DateTime now) {
    queuePosition = position;
    this.dealId = dealId;
    _set(RequestStatus.queued, now);
  }

  /// The deal ahead fell through; this request is open again (FR-20).
  void requeue(DateTime now) {
    queuePosition = null;
    dealId = null;
    _set(RequestStatus.open, now);
  }

  /// The buyer confirmed the deal.
  void confirm(DateTime now) => _set(RequestStatus.confirmed, now);

  /// The buyer passed on the accepted deal (FR-20).
  void pass(DateTime now) => _end(RequestStatus.passed, now);

  /// The buyer didn't confirm in time (FR-20).
  void timeOut(DateTime now) => _end(RequestStatus.timedOut, now);

  /// The buyer or the seller cancelled the deal (FR-42).
  void cancel(DateTime now) => _end(RequestStatus.cancelled, now);

  /// The buyer takes the request back before it is accepted.
  void withdraw(DateTime now) {
    _check(canWithdraw, 'withdraw');
    _end(RequestStatus.withdrawn, now);
  }

  /// Sold to someone else, or expired.
  void close(DateTime now) => _end(RequestStatus.closed, now);

  void _end(RequestStatus status, DateTime now) {
    queuePosition = null;
    closedAt = now;
    _set(status, now);
  }

  void _set(RequestStatus status, DateTime now) {
    this.status = status;
    updatedAt = now;
  }

  void _check(bool ok, String action) {
    if (!ok) throw StateError('Cannot $action a ${status.name} request');
  }

  /// The Firestore fields for this request.
  Map<String, dynamic> toMap() => {
        'itemId': itemId,
        'sellerId': sellerId,
        'buyerId': buyerId,
        'buyerHandoffId': buyerHandoffId,
        'buyerUnitId': buyerUnitId,
        'buyerName': buyerName,
        'buyerUnitLabel': buyerUnitLabel,
        'buyerMoveDate': buyerMoveDate,
        'itemTitle': itemTitle,
        'itemPhotoUrl': itemPhotoUrl,
        'isSameUnit': isSameUnit,
        'type': type.name,
        'status': status.name,
        'offers': [for (final o in offers) o.toMap()],
        'queuePosition': queuePosition,
        'dealId': dealId,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'acceptedAt': acceptedAt,
        'confirmBy': confirmBy,
        'closedAt': closedAt,
      };

  /// Reads a request stored under [id].
  factory Request.fromMap(String id, Map<String, dynamic> data) {
    DateTime? date(String key) => (data[key] as DateTime?)?.toUtc();
    final createdAt = date('createdAt') ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    final offers = [
      for (final o in (data['offers'] as List?) ?? const []) Offer.fromMap(Map<String, dynamic>.from(o as Map)),
    ];
    return Request(
      id: id,
      itemId: data['itemId'] as String? ?? '',
      sellerId: data['sellerId'] as String? ?? '',
      buyerId: data['buyerId'] as String? ?? '',
      buyerHandoffId: data['buyerHandoffId'] as String? ?? '',
      buyerUnitId: data['buyerUnitId'] as String? ?? '',
      buyerName: data['buyerName'] as String? ?? '',
      buyerUnitLabel: data['buyerUnitLabel'] as String? ?? '',
      buyerMoveDate: date('buyerMoveDate'),
      itemTitle: data['itemTitle'] as String? ?? '',
      itemPhotoUrl: data['itemPhotoUrl'] as String?,
      isSameUnit: data['isSameUnit'] as bool? ?? false,
      type: RequestType.fromName(data['type'] as String?),
      status: RequestStatus.fromName(data['status'] as String?),
      offers: offers.isEmpty ? [Offer(from: OfferParty.buyer, amountCents: 0, createdAt: createdAt)] : offers,
      queuePosition: (data['queuePosition'] as num?)?.toInt(),
      dealId: data['dealId'] as String?,
      createdAt: createdAt,
      updatedAt: date('updatedAt'),
      acceptedAt: date('acceptedAt'),
      confirmBy: date('confirmBy'),
      closedAt: date('closedAt'),
    );
  }
}
