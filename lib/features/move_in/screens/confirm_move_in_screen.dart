import 'package:flutter/material.dart';

import '../../../core/utils/money_utils.dart';
import '../../../data/models/move_in_check.dart';

/// Before confirming the move-in check: what was received, and the new
/// balance owed to each seller (guide 5.13). For example, if the desk is
/// missing, the balance to Maya changes from $55 to $30. Returns true to confirm.
Future<bool> showConfirmMoveIn(BuildContext context, MoveInCheck check) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => _ConfirmMoveInDialog(check: check),
  );
  return confirmed ?? false;
}

class _ConfirmMoveInDialog extends StatelessWidget {
  const _ConfirmMoveInDialog({required this.check});

  final MoveInCheck check;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final mismatched = check.mismatchedEntries();

    return AlertDialog(
      title: const Text('Confirm your move-in?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final b in check.balancesBySeller()) ...[
              Text(b.sellerName, style: theme.textTheme.titleSmall),
              Text(
                b.amountCents == b.originalCents
                    ? (b.nothingToPay() ? 'Nothing to pay' : 'You owe ${MoneyUtils.format(b.amountCents)}')
                    : 'You owe ${MoneyUtils.format(b.amountCents)}, not ${MoneyUtils.format(b.originalCents)}',
                style: theme.textTheme.bodyLarge,
              ),
              for (final e in check.missingEntries().where((e) => e.sellerId == b.sellerId))
                Text('${e.itemTitle} is missing, so it is taken off.', style: muted),
              const SizedBox(height: 12),
            ],
            if (mismatched.isNotEmpty)
              Text(
                "${mismatched.map((e) => e.itemTitle).join(', ')} didn't match the photos. "
                "The seller is told, but the balance doesn't change. Agree on any change between you.",
                style: muted,
              ),
            const SizedBox(height: 8),
            Text("You can't change your answers after confirming.", style: muted),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Go back')),
        TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirm')),
      ],
    );
  }
}
