// Model: Offer, OfferParty. Price history of a request: buyer offers and seller counters (FR-15, FR-16).

/// Who made an offer, and which side cancelled a deal.
enum OfferParty {
  buyer,
  seller;

  static OfferParty fromName(String? name) => name == seller.name ? seller : buyer;
}

/// One price in a request's history: the buyer's first price, then counters
/// and new offers in turn (FR-15, FR-16).
class Offer {
  const Offer({required this.from, required this.amountCents, required this.createdAt, this.message});

  final OfferParty from;
  final int amountCents;
  final String? message;
  final DateTime createdAt;

  Map<String, dynamic> toMap() => {
        'from': from.name,
        'amountCents': amountCents,
        'message': message,
        'createdAt': createdAt,
      };

  factory Offer.fromMap(Map<String, dynamic> data) => Offer(
        from: OfferParty.fromName(data['from'] as String?),
        amountCents: (data['amountCents'] as num?)?.toInt() ?? 0,
        message: data['message'] as String?,
        createdAt: (data['createdAt'] as DateTime?)?.toUtc() ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      );
}
