import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/utils/money_utils.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/item_photo.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../data/models/move_in_check.dart';
import '../../listing/widgets/photo_strip.dart';
import '../controllers/move_in_controller.dart';
import 'confirm_move_in_screen.dart';

/// The move-in check (US-7, FR-26). For each item: the seller's photo next to
/// the buyer's, "Here" or "Missing", and "Matches photos" or not. Only missing
/// items change what the buyer owes; a mismatch is reported with a note.
class MoveInCheckScreen extends StatelessWidget {
  /// Creates the move-in check screen.
  const MoveInCheckScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.watch<MoveInController>();
    final check = c.check;

    if (c.loading) return Scaffold(appBar: AppBar(title: const Text('Move-in check')), body: const LoadingView());
    if (check == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Move-in check')),
        body: ErrorRetryView(message: c.error?.message ?? "We couldn't open your move-in check."),
      );
    }
    if (check.isConfirmed) {
      return Scaffold(
        appBar: AppBar(title: const Text('Move-in check')),
        body: ErrorRetryView(
          message: 'You confirmed this move-in. Next, pay each seller.',
          onRetry: () => context.pushReplacement(Routes.payBalance(c.buyerHandoffId)),
          retryLabel: 'Pay balances',
        ),
      );
    }

    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final bySeller = <String, List<MoveInEntry>>{};
    for (final e in check.entries) {
      bySeller.putIfAbsent(e.sellerId, () => []).add(e);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Move-in check')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Text(
              "Check each item against the seller's photo. Only missing items change what you owe.",
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 8),
            Semantics(liveRegion: true, child: Text('${c.answered} of ${c.total} checked', style: muted)),
            for (final entries in bySeller.values) ...[
              const SizedBox(height: 16),
              Semantics(
                header: true,
                child: Text(
                  'FROM ${entries.first.sellerName.toUpperCase()}, '
                  '${entries.first.isSameUnit ? 'YOUR UNIT' : entries.first.sellerUnitLabel.toUpperCase()}',
                  style: theme.textTheme.labelLarge,
                ),
              ),
              const SizedBox(height: 8),
              for (final e in entries) _EntryCard(key: ValueKey(e.dealId), entry: e),
            ],
            if (c.error != null) ...[
              const SizedBox(height: 12),
              Semantics(liveRegion: true, child: Text(c.error!.message, style: TextStyle(color: theme.colorScheme.error))),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: PrimaryButton(
            label: c.canConfirm ? 'Review and confirm' : 'Check every item to continue',
            loading: c.busy,
            onPressed: c.canConfirm ? () => _confirm(context, c, check) : null,
          ),
        ),
      ),
    );
  }

  static Future<void> _confirm(BuildContext context, MoveInController c, MoveInCheck check) async {
    if (!await showConfirmMoveIn(context, check) || !context.mounted) return;
    if (await c.confirm() && context.mounted) {
      context.pushReplacement(Routes.payBalance(c.buyerHandoffId));
    }
  }
}

class _EntryCard extends StatefulWidget {
  const _EntryCard({super.key, required this.entry});

  final MoveInEntry entry;

  @override
  State<_EntryCard> createState() => _EntryCardState();
}

class _EntryCardState extends State<_EntryCard> {
  late final TextEditingController _note = TextEditingController(text: widget.entry.note ?? '');

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.read<MoveInController>();
    final e = widget.entry;
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final balance = e.isMissing()
        ? 'Missing: nothing to pay for it'
        : 'Balance ${MoneyUtils.format(e.originalBalanceCents)}';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(e.itemTitle, style: theme.textTheme.titleMedium),
            Text(balance, style: muted),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _PhotoBox(
                  label: "Seller's photo",
                  child: ItemPhoto(url: e.sellerPhotoUrl, semanticLabel: "Seller's photo of ${e.itemTitle}"),
                ),
                _PhotoBox(
                  label: 'Your photo',
                  child: e.buyerPhotos.isEmpty
                      ? Semantics(
                          button: true,
                          label: 'Add your photo of ${e.itemTitle}',
                          excludeSemantics: true,
                          child: InkWell(
                            onTap: c.busy || e.buyerPhotos.length >= MoveInEntry.maxPhotos ? null : () => _addPhoto(context, c),
                            child: Center(child: Icon(Icons.add_a_photo_outlined, color: theme.colorScheme.primary)),
                          ),
                        )
                      : ItemPhoto(url: e.buyerPhotos.last.url, semanticLabel: 'Your photo of ${e.itemTitle}'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _Choice(
              label: 'Is it here?',
              value: e.present,
              yes: 'Here',
              no: 'Missing',
              onChanged: (v) => c.setPresent(e.dealId, v),
            ),
            if (e.present == true) ...[
              const SizedBox(height: 8),
              _Choice(
                label: 'Does it match the photos?',
                value: e.matchesPhotos,
                yes: 'Matches photos',
                no: "Doesn't match",
                onChanged: (v) => c.setMatches(e.dealId, v),
              ),
            ],
            if (e.isMismatch()) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _note,
                maxLength: MoveInEntry.maxNoteLength,
                minLines: 1,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: "What's different?",
                  helperText: 'The seller is told. The balance stays the same.',
                ),
                onChanged: (v) => c.setNote(e.dealId, v),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _addPhoto(BuildContext context, MoveInController c) async {
    final source = await choosePhotoSource(context);
    if (source != null) await c.addPhoto(widget.entry.dealId, source);
  }
}

class _PhotoBox extends StatelessWidget {
  const _PhotoBox({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 120,
            height: 120,
            color: theme.colorScheme.primaryContainer,
            child: child,
          ),
        ),
        const SizedBox(height: 4),
        ExcludeSemantics(child: Text(label, style: theme.textTheme.labelMedium)),
      ],
    );
  }
}

/// Two choices with nothing picked until the buyer answers.
class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.value, required this.yes, required this.no, required this.onChanged});

  final String label;
  final bool? value;
  final String yes;
  final String no;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.titleSmall),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(label: Text(yes), selected: value == true, onSelected: (_) => onChanged(true)),
            ChoiceChip(label: Text(no), selected: value == false, onSelected: (_) => onChanged(false)),
          ],
        ),
      ],
    );
  }
}
