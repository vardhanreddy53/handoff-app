import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/utils/money_utils.dart';
import '../../../core/utils/time_formatter.dart';
import '../../../core/widgets/item_photo.dart';
import '../../../data/models/request.dart';
import '../controllers/my_items_controller.dart';

/// The buyer's side of My items (FR-23). For now: requests still in play,
/// with accepted ones leading to the deal (FR-20). Items bought, grouped by
/// seller and unit with the advance paid and the balance due, come with the
/// advance work (Sprint 4).
class BuyingTab extends StatelessWidget {
  const BuyingTab({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final myItems = context.watch<MyItemsController>();
    final requests = myItems.myRequests;
    final isBuying = myItems.isBuying;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        if (requests.isNotEmpty) ...[
          Semantics(
            header: true,
            child: Text('YOUR REQUESTS (${requests.length})', style: theme.textTheme.labelLarge),
          ),
          const SizedBox(height: 8),
          for (final r in requests) _RequestRow(request: r),
          const SizedBox(height: 16),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(requests.isEmpty ? 'Nothing bought yet' : 'Bought items', style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  'Items you buy show up here, grouped by seller and unit, with the advance paid and the balance due.',
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 12),
                if (isBuying)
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
        RequestStatus.confirmed => 'Yours. Check it on move-in day.',
        _ => 'Waiting for the seller',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final toDeal = (request.status == RequestStatus.accepted || request.status == RequestStatus.confirmed) &&
        request.dealId != null;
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
