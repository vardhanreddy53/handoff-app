import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/utils/money_utils.dart';
import '../../../core/utils/time_formatter.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../../core/widgets/item_photo.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../data/models/deal.dart';
import '../../../data/models/item.dart';
import '../../../data/models/request.dart';
import '../../../data/models/request_sort.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../browse/screens/sort_sheet.dart';
import '../../chat/widgets/message_button.dart';
import '../controllers/requests_controller.dart';
import 'accept_sheet.dart';
import 'offer_sheet.dart';

/// Wireframe 07. Every request on one item: the buyer's name, the unit they're
/// moving into, and their price, with Counter and Accept (FR-16, FR-18). Sort
/// by amount, newest, or unit (FR-17). Once a request is accepted: the deal,
/// who is next in line (FR-19), and Cancel deal (FR-42).
class RequestsScreen extends StatelessWidget {
  /// Creates the Requests screen. Needs a [RequestsController] above it.
  const RequestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final requests = context.watch<RequestsController>();
    final item = requests.item;

    if (requests.loading) return Scaffold(appBar: AppBar(title: const Text('Requests')), body: const LoadingView());
    if (item == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Requests')),
        body: ErrorRetryView(message: requests.error?.message ?? "We couldn't find this item."),
      );
    }

    final deal = requests.deal;
    final pending = requests.pending;
    final line = requests.nextInLine;
    final timeZone = context.watch<AuthController>().user?.timeZone ?? '';

    return Scaffold(
      appBar: AppBar(title: const Text('Requests')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            _ItemHeader(item: item, count: requests.activeCount),
            const SizedBox(height: 12),
            if (requests.error != null) ...[
              Semantics(
                liveRegion: true,
                child: Text(requests.error!.message, style: TextStyle(color: theme.colorScheme.error)),
              ),
              const SizedBox(height: 12),
            ],
            if (deal != null) ...[
              _DealCard(
                deal: deal,
                request: requests.accepted,
                chatButton: requests.accepted == null ? null : _messageButton(context, requests.accepted!, item),
                now: requests.now(),
                timeZone: timeZone,
                busy: requests.busy,
                onCancel: () => _cancelDeal(context, requests, deal),
              ),
              if (line.isNotEmpty) ...[
                const SizedBox(height: 16),
                _SectionTitle(text: 'Next in line (${line.length})'),
                const SizedBox(height: 8),
                for (final r in line) _LineRow(request: r),
              ],
            ] else if (item.isAvailable())
              _Banner(
                text: 'Requests stay open until ${TimeFormatter.formatBostonDate(item.expiresAt)}. '
                    'Take your time and pick the one you prefer.',
              ),
            if (deal == null) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _SectionTitle(text: 'Requests (${pending.length})')),
                  if (pending.length > 1)
                    TextButton.icon(
                      onPressed: () => _chooseSort(context, requests),
                      iconAlignment: IconAlignment.end,
                      icon: const Icon(Icons.expand_more),
                      label: Text(requests.sort.label),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (pending.isEmpty)
                Text(
                  'No requests yet. They show up here as soon as someone sends one.',
                  style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                )
              else
                for (final r in pending)
                  _RequestCard(
                    request: r,
                    item: item,
                    chatButton: _messageButton(context, r, item),
                    enabled: requests.canAccept,
                    onCounter: () => _counter(context, requests, r),
                    onAccept: () => _accept(context, requests, r),
                  ),
            ],
          ],
        ),
      ),
    );
  }

  /// Opens the chat with this buyer, starting it if needed (FR-36).
  static Widget _messageButton(BuildContext context, Request request, Item item) {
    final seller = context.read<AuthController>().user;
    return MessageButton(
      compact: true,
      label: 'Message ${request.buyerName.split(' ').first}',
      enabled: seller != null,
      start: (chats) => chats.startAsSeller(
        request: request,
        sellerMoveOut: item.expiresAt,
        sellerId: seller!.id,
        sellerName: seller.name,
      ),
    );
  }

  static Future<void> _chooseSort(BuildContext context, RequestsController requests) async {
    final result = await SortSheet.show<RequestSortField>(
      context,
      title: 'Sort requests',
      options: [
        for (final f in RequestSortField.values)
          SortOption(
            field: f,
            label: f.label,
            ascendingLabel: f.ascendingLabel,
            descendingLabel: f.descendingLabel,
            naturalOrder: f.naturalOrder,
          ),
      ],
      field: requests.sort.field,
      order: requests.sort.order,
      remember: requests.remember,
    );
    if (result != null) await requests.setSort(RequestSort(result.field, result.order), remember: result.remember);
  }

  static Future<void> _counter(BuildContext context, RequestsController requests, Request request) async {
    final result = await showCounterSheet(context, request: request);
    if (result == null || !context.mounted) return;
    if (await requests.counter(request, result.cents, result.message) && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Counter sent.')));
    }
  }

  static Future<void> _accept(BuildContext context, RequestsController requests, Request request) async {
    final advance = await showAcceptSheet(context, request: request);
    if (advance == null || !context.mounted) return;
    if (await requests.accept(request, advance) && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Request accepted.')));
    }
  }

  static Future<void> _cancelDeal(BuildContext context, RequestsController requests, Deal deal) async {
    final reason = await showCancelDealDialog(context, otherName: deal.buyerName, deal: deal);
    if (reason == null || !context.mounted) return;
    if (await requests.cancelDeal(reason.isEmpty ? null : reason) && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Deal cancelled. The item is listed again.')));
    }
  }
}

/// Asks before cancelling a deal (FR-42), with an optional reason. Returns
/// null if the user keeps the deal, or the reason (possibly empty).
Future<String?> showCancelDealDialog(BuildContext context, {required String otherName, required Deal deal}) {
  final first = otherName.trim().split(RegExp(r'\s+')).first;
  final who = first.isEmpty ? 'The other person' : first;
  return showDialog<String>(
    context: context,
    builder: (context) => _CancelDealDialog(who: who),
  );
}

class _CancelDealDialog extends StatefulWidget {
  const _CancelDealDialog({required this.who});

  final String who;

  @override
  State<_CancelDealDialog> createState() => _CancelDealDialogState();
}

class _CancelDealDialogState extends State<_CancelDealDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Cancel this deal?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${widget.who} is told, and the item is listed again unless your move-out has passed. '
            'Handoff does not refund any money already paid. Settle it between you.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reason,
            maxLength: Request.maxMessageLength,
            decoration: const InputDecoration(hintText: 'Reason (optional)'),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Keep deal')),
        TextButton(onPressed: () => Navigator.pop(context, _reason.text.trim()), child: const Text('Cancel deal')),
      ],
    );
  }
}

class _ItemHeader extends StatelessWidget {
  const _ItemHeader({required this.item, required this.count});

  final Item item;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox.square(dimension: 48, child: ItemPhoto(url: item.coverUrl)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.title, style: theme.textTheme.titleMedium),
                  Text(
                    '${item.isFree ? 'Listed as free' : 'Listed at ${item.priceLabel}'}. '
                    '${count == 1 ? '1 request' : '$count requests'}',
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: theme.colorScheme.primaryContainer, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Icon(Icons.schedule, color: theme.colorScheme.onPrimaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onPrimaryContainer)),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) =>
      Semantics(header: true, child: Text(text.toUpperCase(), style: Theme.of(context).textTheme.labelLarge));
}

/// "Moving into Unit 2, Sep 1"
String _movingInto(Request r) {
  final date = r.buyerMoveDate == null ? '' : ', ${TimeFormatter.formatBostonDate(r.buyerMoveDate!)}';
  return 'Moving into ${r.buyerUnitLabel.isEmpty ? 'your building' : r.buyerUnitLabel}$date';
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.request,
    required this.item,
    required this.chatButton,
    required this.enabled,
    required this.onCounter,
    required this.onAccept,
  });

  final Request request;
  final Item item;
  final Widget chatButton;
  final bool enabled;
  final VoidCallback onCounter;
  final VoidCallback onAccept;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final countered = request.status == RequestStatus.countered;
    final amount = MoneyUtils.format(request.currentAmountCents());
    final kind = countered
        ? 'Your counter'
        : request.offers.length > 1
            ? 'New offer'
            : request.type == RequestType.buy
                ? (item.isFree ? 'Asked for it' : 'Buy at price')
                : 'Offer';
    final message = request.latestOffer().from == request.offers.first.from ? request.latestOffer().message : null;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InitialsAvatar(name: request.buyerName, radius: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(request.buyerName, style: theme.textTheme.titleMedium),
                          if (request.isSameUnit) const _Tag(text: 'Your unit'),
                        ],
                      ),
                      Text(_movingInto(request), style: muted),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(amount, style: theme.textTheme.titleLarge),
                    Text(kind, style: muted),
                  ],
                ),
                const SizedBox(width: 8),
                chatButton,
              ],
            ),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text('"$message"', style: theme.textTheme.bodyMedium),
            ],
            const SizedBox(height: 12),
            if (countered)
              Text('Waiting for ${request.buyerName.split(' ').first} to answer your counter.', style: muted)
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(onPressed: enabled ? onCounter : null, child: const Text('Counter')),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: FilledButton(onPressed: enabled ? onAccept : null, child: const Text('Accept'))),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: theme.colorScheme.primaryContainer, borderRadius: BorderRadius.circular(10)),
      child: Text(text, style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onPrimaryContainer)),
    );
  }
}

/// The accepted request: price, advance, and where the deal stands (FR-20).
class _DealCard extends StatelessWidget {
  const _DealCard({
    required this.deal,
    required this.request,
    required this.chatButton,
    required this.now,
    required this.timeZone,
    required this.busy,
    required this.onCancel,
  });

  final Deal deal;
  final Request? request;
  final Widget? chatButton;
  final DateTime now;
  final String timeZone;
  final bool busy;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onPrimaryContainer;
    final first = deal.buyerName.split(' ').first;
    final advance = deal.advance.isZero() ? 'No advance' : 'Advance ${MoneyUtils.format(deal.advance.requestedCents)}';
    final change = deal.advance.changeRequestedCents;
    final status = switch (deal.status) {
      DealStatus.awaitingConfirmation when change != null =>
        '$first asked for a ${MoneyUtils.format(change)} advance instead. Answer before '
            '${TimeFormatter.formatDual(deal.confirmBy, timeZone)}.',
      DealStatus.awaitingConfirmation =>
        'Waiting for $first to confirm by ${TimeFormatter.formatDual(deal.confirmBy, timeZone)}. '
            '${TimeFormatter.formatCountdown(deal.confirmBy, now)}.',
      DealStatus.advancePending when deal.needsResend =>
        "You said the advance didn't arrive. $first was asked to send it again.",
      DealStatus.advancePending => '$first says the advance is sent. Check your payment app.',
      DealStatus.sold => 'Sold to $first.',
      DealStatus.checked => '$first checked the item at move-in.',
      _ => '',
    };

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: theme.colorScheme.primaryContainer, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              InitialsAvatar(name: deal.buyerName, radius: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'You accepted ${deal.buyerName}',
                  style: theme.textTheme.titleMedium?.copyWith(color: color),
                ),
              ),
              Text(MoneyUtils.format(deal.agreedPriceCents), style: theme.textTheme.titleLarge?.copyWith(color: color)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$advance. Balance at move-in ${MoneyUtils.format(deal.balanceCents())}.',
            style: theme.textTheme.bodyMedium?.copyWith(color: color),
          ),
          if (request != null)
            Text(_movingInto(request!), style: theme.textTheme.bodyMedium?.copyWith(color: color)),
          const SizedBox(height: 8),
          Semantics(liveRegion: true, child: Text(status, style: theme.textTheme.bodyMedium?.copyWith(color: color))),
          // The advance (FR-21): answer a change request, change it, or check a sent one.
          if (deal.awaitingSellerCheck || (deal.isAwaitingConfirmation && deal.isWindowOpen(now))) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: deal.awaitingSellerCheck || change != null
                  ? FilledButton.tonal(
                      onPressed: busy ? null : () => context.push(Routes.confirmAdvance(deal.id)),
                      child: Text(deal.awaitingSellerCheck ? 'Check the advance' : 'Answer $first'),
                    )
                  : TextButton(
                      onPressed: busy ? null : () => context.push(Routes.confirmAdvance(deal.id)),
                      child: const Text('Change the advance'),
                    ),
            ),
          ],
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ?chatButton,
              TextButton(onPressed: busy ? null : onCancel, child: const Text('Cancel deal')),
            ],
          ),
        ],
      ),
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({required this.request});

  final Request request;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(child: Text('${request.queuePosition ?? ''}')),
      title: Text(request.buyerName),
      subtitle: Text(_movingInto(request)),
      trailing: Text(MoneyUtils.format(request.currentAmountCents()), style: theme.textTheme.titleMedium),
    );
  }
}
