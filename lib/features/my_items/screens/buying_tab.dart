import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/utils/money_utils.dart';
import '../../../core/utils/time_formatter.dart';
import '../../../core/widgets/item_photo.dart';
import '../../../data/models/deal.dart';
import '../../../data/models/request.dart';
import '../controllers/my_items_controller.dart';

/// Wireframe 09, Buying (FR-23): the total due at move-in, every item bought
/// grouped by seller and unit with the advance paid and the balance due, and
/// requests still waiting.
class BuyingTab extends StatelessWidget {
  /// Creates the Buying tab.
  const BuyingTab({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final myItems = context.watch<MyItemsController>();
    final requests = myItems.myRequests;
    final groups = myItems.boughtBySeller;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        if (groups.isNotEmpty) ...[
          _DueCard(
            totalCents: myItems.totalDueCents,
            itemCount: myItems.bought.length,
            sellerCount: myItems.sellerCount,
            moveIn: myItems.moveInDate,
            handoffId: myItems.moveInHandoffId,
            checked: myItems.moveInChecked,
          ),
          for (final g in groups) ...[
            const SizedBox(height: 16),
            Semantics(
              header: true,
              child: Text(
                'FROM ${g.sellerName.toUpperCase()}, ${g.isSameUnit ? 'YOUR UNIT' : g.unitLabel.toUpperCase()}',
                style: theme.textTheme.labelLarge,
              ),
            ),
            const SizedBox(height: 8),
            for (final d in g.deals) _BoughtRow(deal: d),
          ],
          const SizedBox(height: 16),
        ],
        if (requests.isNotEmpty) ...[
          Semantics(
            header: true,
            child: Text('YOUR REQUESTS (${requests.length})', style: theme.textTheme.labelLarge),
          ),
          const SizedBox(height: 8),
          for (final r in requests) _RequestRow(request: r),
          const SizedBox(height: 16),
        ],
        if (groups.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Nothing bought yet', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    'Items you buy show up here, grouped by seller and unit, with the advance paid and the balance due.',
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 12),
                  if (myItems.isBuying)
                    FilledButton(onPressed: () => context.go(Routes.browse), child: const Text('Go to Browse'))
                  else
                    OutlinedButton(
                      onPressed: () => context.push('${Routes.newHandoff}?role=moving-in'),
                      child: const Text("I'm moving in"),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// "Due at move-in, Sep 1. $55. 3 items, 2 sellers."
class _DueCard extends StatelessWidget {
  const _DueCard({
    required this.totalCents,
    required this.itemCount,
    required this.sellerCount,
    required this.moveIn,
    required this.handoffId,
    required this.checked,
  });

  final int totalCents;
  final int itemCount;
  final int sellerCount;
  final DateTime? moveIn;

  /// The move-in to check, or null while every item waits on a seller's advance check.
  final String? handoffId;

  /// The check is done; next is paying.
  final bool checked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final on = theme.colorScheme.onPrimary;
    final when = moveIn == null ? 'Due at move-in' : 'Due at move-in, ${TimeFormatter.formatBostonDate(moveIn!)}';
    final count = '$itemCount ${itemCount == 1 ? 'item' : 'items'}, $sellerCount ${sellerCount == 1 ? 'seller' : 'sellers'}';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: theme.colorScheme.primary, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            label: '$when, ${MoneyUtils.format(totalCents)}, $count',
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text(when, style: theme.textTheme.bodyMedium?.copyWith(color: on)),
                    Text(count, style: theme.textTheme.bodyMedium?.copyWith(color: on)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(MoneyUtils.format(totalCents), style: theme.textTheme.headlineMedium?.copyWith(color: on)),
                const SizedBox(height: 4),
                Text(
                  'Pay each seller after you check the items on move-in day.',
                  style: theme.textTheme.bodyMedium?.copyWith(color: on),
                ),
              ],
            ),
          ),
          if (handoffId != null) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: theme.colorScheme.surface,
                foregroundColor: theme.colorScheme.primary,
              ),
              onPressed: () => context.push(checked ? Routes.payBalance(handoffId!) : Routes.moveInCheck(handoffId!)),
              icon: Icon(checked ? Icons.payments_outlined : Icons.fact_check_outlined),
              label: Text(checked ? 'Pay balances' : 'Start move-in check'),
            ),
          ],
        ],
      ),
    );
  }
}

class _BoughtRow extends StatelessWidget {
  const _BoughtRow({required this.deal});

  final Deal deal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final advance = deal.advance.isZero() ? 'No advance' : 'Advance ${MoneyUtils.format(deal.advance.amountCents())}';
    final tag = deal.status == DealStatus.advancePending ? 'Advance sent' : 'Sold';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(Routes.deal(deal.id)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox.square(dimension: 48, child: ItemPhoto(url: deal.itemPhotoUrl)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(deal.itemTitle, style: theme.textTheme.titleMedium),
                    Text(
                      '${MoneyUtils.format(deal.agreedPriceCents)}. $advance, due ${MoneyUtils.format(deal.balanceCents())}',
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(tag, style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onPrimaryContainer)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RequestRow extends StatelessWidget {
  const _RequestRow({required this.request});

  final Request request;

  /// Where the request stands, in a few words.
  static String statusLine(Request r) => switch (r.status) {
        RequestStatus.countered => 'The seller countered. Answer on the item page.',
        RequestStatus.queued => r.queuePosition == 1 ? 'Next in line' : 'Number ${r.queuePosition} in line',
        RequestStatus.accepted => r.confirmBy == null
            ? 'Accepted. Confirm or pass.'
            : 'Accepted. Confirm by ${TimeFormatter.formatBostonDate(r.confirmBy!, withTime: true)} Boston.',
        _ => 'Waiting for the seller',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final toDeal = request.status == RequestStatus.accepted && request.dealId != null;
    final needsAction = request.status == RequestStatus.accepted || request.status == RequestStatus.countered;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(toDeal ? Routes.deal(request.dealId!) : Routes.browseItem(request.itemId)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox.square(dimension: 56, child: ItemPhoto(url: request.itemPhotoUrl)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(request.itemTitle.isEmpty ? 'Item' : request.itemTitle, style: theme.textTheme.titleMedium),
                    Text(
                      statusLine(request),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: needsAction ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(MoneyUtils.format(request.currentAmountCents()), style: theme.textTheme.titleMedium),
            ],
          ),
        ),
      ),
    );
  }
}
