import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/utils/money_utils.dart';
import '../../../core/utils/time_formatter.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/item_tile.dart';
import '../../../data/models/balance_payment.dart';
import '../../../data/models/handoff.dart';
import '../../../data/models/item.dart';
import '../controllers/my_items_controller.dart';

/// The seller's list (FR-23): drafts to finish, unsold items, and sold items,
/// with an "Add item" button and a warning before unsold items expire (FR-25).
/// Request counts and next in line are added with requests (Sprint 3).
class SellingTab extends StatelessWidget {
  /// Creates the Selling tab.
  const SellingTab({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final myItems = context.watch<MyItemsController>();

    if (myItems.error != null) {
      return ErrorRetryView(message: myItems.error!.message, onRetry: myItems.retry);
    }
    if (myItems.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (myItems.sellingHandoffs.isEmpty) {
      return const _NotMovingOut();
    }

    final listable = myItems.listableHandoffs;
    final warning = myItems.expiryWarning;
    final empty = myItems.drafts.isEmpty && myItems.unsold.isEmpty && myItems.sold.isEmpty && myItems.expired.isEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        if (warning != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.tertiaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.schedule, color: theme.colorScheme.onTertiaryContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _warningText(warning.count, warning.days),
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onTertiaryContainer),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        FilledButton.icon(
          onPressed: listable.isEmpty ? null : () => _addItem(context, listable),
          icon: const Icon(Icons.add),
          label: const Text('Add item'),
        ),
        if (listable.isEmpty) ...[
          const SizedBox(height: 6),
          Text(
            'Your move-out time has passed, so you can no longer list items.',
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: 8),
        if (empty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              'Nothing listed yet. Take a few photos of an item and the app drafts the listing for you.',
              style: theme.textTheme.bodyLarge,
            ),
          ),
        _Section(
          title: 'Drafts',
          items: myItems.drafts,
          subtitle: (_) => 'Draft. Finish it to publish.',
          onTap: (item) => context.push(Routes.finishDraft(item.id)),
        ),
        _Section(
          title: 'Unsold',
          items: myItems.unsold,
          subtitle: (item) => _unsoldLine(myItems, item),
          onTap: (item) => context.push(
            item.status == ItemStatus.advancePending && item.dealId != null
                ? Routes.confirmAdvance(item.dealId!)
                : Routes.manageItem(item.id),
          ),
        ),
        _Section(
          title: 'Sold',
          items: myItems.sold,
          tag: 'Sold',
          subtitle: (item) => _soldLine(myItems, item),
          onTap: (item) {
            final owed = myItems.owedFor(item);
            context.push(owed == null ? Routes.manageItem(item.id) : Routes.confirmBalance(owed.id));
          },
        ),
        _Section(
          title: 'Expired or hidden',
          items: myItems.expired,
          subtitle: (item) => item.status == ItemStatus.hidden ? 'Hidden after a report' : 'Expired at move-out',
          onTap: (item) => context.push(Routes.manageItem(item.id)),
        ),
      ],
    );
  }

  /// "2 requests. Expires Aug 31", or who was accepted and who is next in line (FR-19, FR-23).
  static String _unsoldLine(MyItemsController myItems, Item item) {
    final accepted = myItems.acceptedRequest(item)?.buyerName ?? 'the buyer';
    final next = myItems.nextInLine(item)?.buyerName;
    final nextText = next == null ? '' : ' Next in line: ${_withPeriod(next)}';
    return switch (item.status) {
      ItemStatus.accepted => 'Waiting for $accepted to confirm.$nextText',
      ItemStatus.advancePending => 'Check the advance from ${_withPeriod(accepted)}$nextText',
      _ => switch (myItems.requestCount(item)) {
          0 => 'Listed. No requests yet. Expires ${TimeFormatter.formatBostonDate(item.expiresAt)}',
          1 => '1 request. Expires ${TimeFormatter.formatBostonDate(item.expiresAt)}',
          final n => '$n requests. Expires ${TimeFormatter.formatBostonDate(item.expiresAt)}',
        },
    };
  }

  /// After the buyer's move-in check: what's owed, or paid and waiting for you (FR-28).
  static String? _soldLine(MyItemsController myItems, Item item) {
    final owed = myItems.owedFor(item);
    final buyer = owed?.buyerName ?? 'The buyer';
    return switch (owed?.status) {
      null => item.status == ItemStatus.completed ? 'Handoff complete.' : null,
      PaymentStatus.due => 'Checked at move-in. $buyer owes you ${MoneyUtils.format(owed!.amountCents)}.',
      PaymentStatus.markedPaid => '${_withPeriod(buyer)} paid ${MoneyUtils.format(owed!.amountCents)}. Tap to confirm.',
      PaymentStatus.confirmed || PaymentStatus.nothingToPay => 'Handoff complete.',
    };
  }

  /// Names like "Arjun R." already end with a period.
  static String _withPeriod(String text) => text.endsWith('.') ? text : '$text.';

  static String _warningText(int count, int days) {
    final what = count == 1 ? '1 unsold item expires' : '$count unsold items expire';
    return switch (days) {
      0 => '$what today.',
      1 => '$what tomorrow.',
      _ => '$what in $days days.',
    };
  }

  static Future<void> _addItem(BuildContext context, List<Handoff> handoffs) async {
    final handoff = handoffs.length == 1
        ? handoffs.single
        : await showModalBottomSheet<Handoff>(
            context: context,
            showDragHandle: true,
            builder: (context) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ListTile(title: Text('Which place are you listing from?')),
                  for (final h in handoffs)
                    ListTile(
                      leading: const Icon(Icons.outbox_outlined),
                      title: Text([h.addressLabel, h.unitLabel].where((p) => p.isNotEmpty).join(', ')),
                      subtitle: Text('Moving out ${TimeFormatter.formatBostonDate(h.moveDate)}'),
                      onTap: () => Navigator.pop(context, h),
                    ),
                ],
              ),
            ),
          );
    if (handoff != null && context.mounted) await context.push(Routes.newItemFor(handoff.id));
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.items, required this.onTap, this.subtitle, this.tag});

  final String title;
  final List<Item> items;
  final void Function(Item item) onTap;
  final String? Function(Item item)? subtitle;
  final String? tag;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Semantics(
          header: true,
          child: Text('${title.toUpperCase()} (${items.length})', style: theme.textTheme.labelLarge),
        ),
        const SizedBox(height: 8),
        for (final item in items) ...[
          ItemTile(item: item, subtitle: subtitle?.call(item), tag: tag, onTap: () => onTap(item)),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _NotMovingOut extends StatelessWidget {
  const _NotMovingOut();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("You're not moving out yet", style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  'Add the address you are leaving and your move-out date to start listing items.',
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => context.push('${Routes.newHandoff}?role=${HandoffRole.movingOut.routeParam}'),
                  child: const Text("I'm moving out"),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
