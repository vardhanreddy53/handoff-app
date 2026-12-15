import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/utils/money_utils.dart';
import '../../../core/utils/time_formatter.dart';
import '../../../data/models/item.dart';
import '../../../data/models/request.dart';
import '../controllers/buyer_request_controller.dart';
import '../screens/offer_sheet.dart';

/// The bottom of the item page for a buyer (wireframe 06): "Offer a price"
/// and "Buy for $40" before they send a request, then where their request
/// stands, with the actions that fit (FR-15, FR-16, FR-19, FR-20).
///
/// Needs a [BuyerRequestController] above it.
class MyRequestPanel extends StatelessWidget {
  /// Creates the panel for [item].
  const MyRequestPanel({super.key, required this.item, required this.sellerFirstName});

  /// The item the buyer is looking at.
  final Item item;
  /// The seller's first name, or empty to say "The seller".
  final String sellerFirstName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mine = context.watch<BuyerRequestController>();
    final request = mine.request;
    final seller = sellerFirstName.isEmpty ? 'The seller' : sellerFirstName;
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (mine.error != null) ...[
          Semantics(
            liveRegion: true,
            child: Text(mine.error!.message, style: TextStyle(color: theme.colorScheme.error), textAlign: TextAlign.center),
          ),
          const SizedBox(height: 8),
        ],
        if (request == null) ...[
          Row(
            children: [
              if (!item.isFree) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: mine.canSend ? () => _send(context, mine, RequestType.offer) : null,
                    child: const Text('Offer a price'),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: FilledButton(
                  onPressed: mine.canSend ? () => _send(context, mine, RequestType.buy) : null,
                  child: Text(item.isFree ? 'Ask for it' : 'Buy for ${item.priceLabel}'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text('$seller sees your name and unit, not your phone or email.', style: muted, textAlign: TextAlign.center),
        ] else
          _Status(request: request, seller: seller, mine: mine),
      ],
    );
  }

  Future<void> _send(BuildContext context, BuyerRequestController mine, RequestType type) async {
    final result = await showOfferSheet(context, item: item, type: type, sellerFirstName: sellerFirstName);
    if (result == null || !context.mounted) return;
    final ok = await mine.send(
      item,
      type: type,
      offerCents: type == RequestType.offer ? result.cents : null,
      message: result.message,
    );
    if (ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Request sent.')));
    }
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.request, required this.seller, required this.mine});

  final Request request;
  final String seller;
  final BuyerRequestController mine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final amount = MoneyUtils.format(request.currentAmountCents());
    final busy = mine.busy;

    final (String title, String? detail) = switch (request.status) {
      RequestStatus.countered => (
          '$seller countered with $amount',
          request.latestOffer().message,
        ),
      RequestStatus.queued => (
          request.queuePosition == 1 ? "You're next in line" : "You're number ${request.queuePosition} in line",
          'Someone else was accepted first. If that deal falls through, the item reopens and you are told.',
        ),
      RequestStatus.accepted => (
          '$seller accepted your request',
          request.confirmBy == null ? null : 'Confirm by ${TimeFormatter.formatBostonDate(request.confirmBy!, withTime: true)} Boston.',
        ),
      RequestStatus.confirmed => ('You confirmed this item', 'It is on your list in My items.'),
      _ => (
          request.type == RequestType.buy ? 'You asked to buy for $amount' : 'You offered $amount',
          'Waiting for $seller. Your request stays open until the item is sold, the listing expires, or you withdraw it.',
        ),
    };

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(title, style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.onPrimaryContainer)),
          ),
          if (detail != null) ...[
            const SizedBox(height: 4),
            Text(detail, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onPrimaryContainer)),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.end,
            children: [
              if (request.status == RequestStatus.countered) ...[
                FilledButton(onPressed: busy ? null : mine.acceptCounter, child: Text('Accept $amount')),
                OutlinedButton(onPressed: busy ? null : () => _offerAgain(context), child: const Text('Offer again')),
              ],
              if (request.status == RequestStatus.accepted || request.status == RequestStatus.confirmed)
                FilledButton(
                  onPressed: request.dealId == null ? null : () => context.push(Routes.deal(request.dealId!)),
                  child: Text(request.status == RequestStatus.accepted ? 'Confirm or pass' : 'Open deal'),
                ),
              if (request.canWithdraw)
                TextButton(onPressed: busy ? null : () => _withdraw(context), child: const Text('Withdraw')),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _offerAgain(BuildContext context) async {
    final result = await showOfferAgainSheet(context, request: request, sellerFirstName: seller);
    if (result != null) await mine.reoffer(result.cents, result.message);
  }

  Future<void> _withdraw(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Withdraw your request?'),
        content: Text('$seller won\'t see it anymore. You can send a new one later if the item is still listed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep it')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Withdraw')),
        ],
      ),
    );
    if (confirmed == true) await mine.withdraw();
  }
}
