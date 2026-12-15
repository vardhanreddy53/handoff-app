// Model: Offer, OfferParty. Price history of a request: buyer offers and seller counters (FR-15, FR-16).

/// Who made an offer, and which side cancelled a deal.
enum OfferParty {
  /// The person who sent the request.
  buyer,
  /// The person who listed the item.
  seller;

  /// The party stored as [name]. Anything else reads as buyer.
  static OfferParty fromName(String? name) => name == seller.name ? seller : buyer;
}

/// One price in a request's history: the buyer's first price, then counters
/// and new offers in turn (FR-15, FR-16).
class Offer {
  /// Creates one price in the history.
  const Offer({required this.from, required this.amountCents, required this.createdAt, this.message});

  /// Who named this price.
  final OfferParty from;
  /// The price in cents.
  final int amountCents;
  /// The note sent with this price, if any.
  final String? message;
  /// When this price was sent.
  final DateTime createdAt;

  /// The map stored for this offer inside its request.
  Map<String, dynamic> toMap() => {
        'from': from.name,
        'amountCents': amountCents,
        'message': message,
        'createdAt': createdAt,
      };

  /// Reads an offer stored inside a request.
  factory Offer.fromMap(Map<String, dynamic> data) => Offer(
        from: OfferParty.fromName(data['from'] as String?),
        amountCents: (data['amountCents'] as num?)?.toInt() ?? 0,
        message: data['message'] as String?,
        createdAt: (data['createdAt'] as DateTime?)?.toUtc() ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      );
}
