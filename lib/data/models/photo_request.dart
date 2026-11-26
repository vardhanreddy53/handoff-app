// Model: PhotoRequest, PhotoRequestStatus. Buyer asks for more photos (FR-12).

enum PhotoRequestStatus {
  open,
  fulfilled,
  cancelled;

  static PhotoRequestStatus fromName(String? name) =>
      values.firstWhere((s) => s.name == name, orElse: () => PhotoRequestStatus.open);
}

/// A buyer asking the seller for more photos of an item (FR-12). Stored in
/// `photoRequests/{id}`. [sellerId] is copied from the item so security rules
/// can let the seller read it without loading the item.
class PhotoRequest {
  PhotoRequest({
    required this.id,
    required this.itemId,
    required this.sellerId,
    required this.buyerId,
    required this.createdAt,
    this.note,
    this.status = PhotoRequestStatus.open,
    this.fulfilledAt,
  });

  static const int maxNoteLength = 200;

  final String id;
  final String itemId;
  final String sellerId;
  final String buyerId;

  /// What the buyer wants to see, for example "the back of the desk".
  final String? note;
  PhotoRequestStatus status;
  final DateTime createdAt;
  DateTime? fulfilledAt;

  bool get isOpen => status == PhotoRequestStatus.open;

  /// The seller added photos. The buyer is notified (FR-12).
  void fulfill(DateTime now) {
    status = PhotoRequestStatus.fulfilled;
    fulfilledAt = now;
  }

  void cancel() => status = PhotoRequestStatus.cancelled;

  Map<String, dynamic> toMap() => {
        'itemId': itemId,
        'sellerId': sellerId,
        'buyerId': buyerId,
        'note': note,
        'status': status.name,
        'createdAt': createdAt,
        'fulfilledAt': fulfilledAt,
      };

  factory PhotoRequest.fromMap(String id, Map<String, dynamic> data) => PhotoRequest(
        id: id,
        itemId: data['itemId'] as String? ?? '',
        sellerId: data['sellerId'] as String? ?? '',
        buyerId: data['buyerId'] as String? ?? '',
        note: data['note'] as String?,
        status: PhotoRequestStatus.fromName(data['status'] as String?),
        createdAt: (data['createdAt'] as DateTime?)?.toUtc() ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        fulfilledAt: (data['fulfilledAt'] as DateTime?)?.toUtc(),
      );
}
