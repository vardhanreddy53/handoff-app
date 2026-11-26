import 'package:flutter/material.dart';

import '../../../core/utils/money_utils.dart';
import '../../../data/models/item.dart';
import '../../../data/models/request.dart';
import '../widgets/amount_sheet.dart';

/// "Buy for $40" or "Offer a price" (FR-15). Before sending, the buyer sees
/// what the seller will see and how long the request lasts (US-5).
Future<AmountResult?> showOfferSheet(
  BuildContext context, {
  required Item item,
  required RequestType type,
  required String sellerFirstName,
}) {
  final seller = sellerFirstName.isEmpty ? 'The seller' : sellerFirstName;
  final notes = [
    "$seller sees your name and the unit you're moving into, not your phone or email.",
    'Your request stays open until the item is sold, the listing expires, or you withdraw it.',
  ];
  final buy = type == RequestType.buy;
  return AmountSheet.show(
    context,
    AmountSheet(
      title: buy ? (item.isFree ? 'Ask for ${item.title}' : 'Buy for ${item.priceLabel}') : 'Offer a price',
      subtitle: buy ? item.title : '${item.title}, listed at ${item.priceLabel}',
      fixedCents: buy ? (item.isFree ? 0 : item.priceCents) : null,
      amountLabel: 'Your offer',
      messageHint: 'Add a message for $seller (optional)',
      notes: notes,
      confirmLabel: (cents) => buy || cents == null ? 'Send request' : 'Offer ${MoneyUtils.format(cents)}',
    ),
  );
}

/// The seller proposes a different price (FR-16).
Future<AmountResult?> showCounterSheet(BuildContext context, {required Request request}) {
  final buyer = _firstName(request.buyerName);
  return AmountSheet.show(
    context,
    AmountSheet(
      title: 'Counter $buyer',
      subtitle: '$buyer offered ${MoneyUtils.format(request.currentAmountCents())}',
      amountLabel: 'Your price',
      messageHint: 'Add a message for $buyer (optional)',
      notes: ['$buyer can take your price, offer again, or withdraw.'],
      confirmLabel: (cents) => cents == null ? 'Send counter' : 'Counter with ${MoneyUtils.format(cents)}',
    ),
  );
}

/// The buyer answers a counter with a new price.
Future<AmountResult?> showOfferAgainSheet(BuildContext context, {required Request request, required String sellerFirstName}) {
  return AmountSheet.show(
    context,
    AmountSheet(
      title: 'Offer again',
      subtitle: '$sellerFirstName asked for ${MoneyUtils.format(request.currentAmountCents())}',
      amountLabel: 'Your offer',
      confirmLabel: (cents) => cents == null ? 'Send offer' : 'Offer ${MoneyUtils.format(cents)}',
    ),
  );
}

String _firstName(String name) {
  final first = name.trim().split(RegExp(r'\s+')).first;
  return first.isEmpty ? 'The buyer' : first;
}
