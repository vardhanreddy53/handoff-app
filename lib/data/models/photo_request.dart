// Model: PhotoRequest, PhotoRequestStatus. Buyer asks for more photos (FR-12).

/// Where a photo request stands (FR-12).
enum PhotoRequestStatus {
  /// Waiting for the seller to add photos.
  open,
  /// The seller added photos.
  fulfilled,
  /// Closed without new photos.
  cancelled;

  /// The status stored as [name]. Unknown values read as [open].
  static PhotoRequestStatus fromName(String? name) =>
      values.firstWhere((s) => s.name == name, orElse: () => PhotoRequestStatus.open);
}

/// A buyer asking the seller for more photos of an item (FR-12). Stored in
/// `photoRequests/{id}`. [sellerId] is copied from the item so security rules
/// can let the seller read it without loading the item.
class PhotoRequest {
  /// Creates a photo request.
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

  /// The longest note, in characters.
  static const int maxNoteLength = 200;

  /// The document id in `photoRequests`.
  final String id;
  /// The item the buyer wants photos of.
  final String itemId;
  /// The seller's user id, copied from the item.
  final String sellerId;
  /// The user id of the buyer who asked.
  final String buyerId;

  /// What the buyer wants to see, for example "the back of the desk".
  final String? note;
  /// Where the request stands.
  PhotoRequestStatus status;
  /// When the buyer asked, in UTC.
  final DateTime createdAt;
  /// When the seller added photos. Null until then.
  DateTime? fulfilledAt;

  /// Still waiting for the seller.
  bool get isOpen => status == PhotoRequestStatus.open;

  /// The seller added photos. The buyer is notified (FR-12).
  void fulfill(DateTime now) {
    status = PhotoRequestStatus.fulfilled;
    fulfilledAt = now;
  }

  /// Closes the request without new photos.
  void cancel() => status = PhotoRequestStatus.cancelled;

  /// The Firestore fields for this request.
  Map<String, dynamic> toMap() => {
        'itemId': itemId,
        'sellerId': sellerId,
        'buyerId': buyerId,
        'note': note,
        'status': status.name,
        'createdAt': createdAt,
        'fulfilledAt': fulfilledAt,
      };

  /// Reads a photo request stored under [id].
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
