import 'package:flutter/material.dart';

import '../../../core/utils/money_utils.dart';
import '../../../data/models/request.dart';
import '../widgets/amount_sheet.dart';

/// The seller accepts a request and sets the advance, from $0 to the agreed
/// price (FR-18, FR-21). The notes explain what accepting does (guide 5.8).
/// Returns the advance in cents, or null if cancelled.
Future<int?> showAcceptSheet(BuildContext context, {required Request request}) async {
  final buyer = request.buyerName.trim().split(RegExp(r'\s+')).first;
  final who = buyer.isEmpty ? 'The buyer' : buyer;
  final price = request.currentAmountCents();
  final result = await AmountSheet.show(
    context,
    AmountSheet(
      title: "Accept $who's request",
      subtitle: 'Agreed price ${MoneyUtils.format(price)}',
      amountLabel: 'Advance you ask for',
      maxCents: price,
      allowMessage: false,
      notes: [
        'The advance is paid to you outside the app, from \$0 up to ${MoneyUtils.format(price)}. '
            '\$0 means the item is sold as soon as $who confirms.',
        'The item is hidden from everyone else.',
        '$who has 24 hours to confirm, or until your move-out time if that is sooner.',
        'Other requests wait in line. If this deal falls through, the item reopens and they are told.',
      ],
      confirmLabel: (cents) => switch (cents) {
        null => 'Accept',
        0 => 'Accept with no advance',
        _ => 'Accept and ask for ${MoneyUtils.format(cents)}',
      },
    ),
  );
  return result?.cents;
}
