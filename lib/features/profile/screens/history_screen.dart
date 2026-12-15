import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/money_utils.dart';
import '../../../core/utils/time_formatter.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../data/models/history_entry.dart';
import '../controllers/history_controller.dart';

/// Wireframe 15 (from Profile). Every past handoff, with what was bought or
/// sold, the amount, the date, and how it ended (FR-39).
class HistoryScreen extends StatelessWidget {
  /// Creates the History screen. Needs a [HistoryController] above it.
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.watch<HistoryController>();

    Widget body;
    if (c.loading) {
      body = const LoadingView();
    } else if (c.error != null) {
      body = ErrorRetryView(message: c.error!.message, onRetry: c.load);
    } else if (c.isEmpty) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No past handoffs yet. Once a move is finished, everything you bought or sold shows up here.',
            style: theme.textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
        ),
      );
    } else {
      final visible = c.visible;
      body = ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          _Summary(summary: c.summary),
          const SizedBox(height: 16),
          SegmentedButton<HistoryFilter>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: HistoryFilter.all, label: Text('All')),
              ButtonSegment(value: HistoryFilter.bought, label: Text('Bought')),
              ButtonSegment(value: HistoryFilter.sold, label: Text('Sold')),
            ],
            selected: {c.filter},
            onSelectionChanged: (s) => c.setFilter(s.first),
          ),
          if (visible.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Text(
                c.filter == HistoryFilter.bought ? 'Nothing bought yet.' : 'Nothing sold or expired yet.',
                style: theme.textTheme.bodyLarge,
              ),
            ),
          for (final p in visible) ...[
            const SizedBox(height: 20),
            Semantics(header: true, child: Text(_header(p), style: theme.textTheme.labelLarge)),
            const SizedBox(height: 8),
            if (p.entries.isEmpty)
              Text(
                p.handoff.isMovingOut ? 'Nothing was listed.' : 'Nothing was bought.',
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            for (final e in p.entries) _EntryRow(entry: e),
          ],
        ],
      );
    }

    return Scaffold(appBar: AppBar(title: const Text('History')), body: SafeArea(child: body));
  }

  /// "SEP 2026 · MOVING IN · 242 MISSION HILL AVE, UNIT 2"
  static String _header(PastHandoff p) {
    final month = DateFormat('MMM y').format(TimeFormatter.toBoston(p.handoff.moveDate));
    final role = p.handoff.isMovingOut ? 'Moving out' : 'Moving in';
    final place = [p.addressLabel, p.unitLabel].where((s) => s.isNotEmpty).join(', ');
    return [month, role, place].where((s) => s.isNotEmpty).join(' · ').toUpperCase();
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.summary});

  final HistorySummary summary;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          spacing: 16,
          runSpacing: 12,
          alignment: WrapAlignment.spaceAround,
          children: [
            _Stat(count: s.bought, what: 'bought', detail: '${MoneyUtils.format(s.paidCents)} paid'),
            _Stat(count: s.sold, what: 'sold', detail: '${MoneyUtils.format(s.receivedCents)} received'),
            _Stat(count: s.expired, what: 'expired', detail: 'unsold'),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.count, required this.what, required this.detail});

  final int count;
  final String what;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$count $what', style: theme.textTheme.titleMedium),
          Text(detail, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.entry});

  final HistoryEntry entry;

  /// "From Maya C. · Sep 1", "From Leo M., Unit 1 · Aug 31", "To Priya S. · May 30", "Unsold at move-out · May 31".
  static String line(HistoryEntry e) {
    final date = TimeFormatter.formatBostonDate(e.date);
    return switch (e.outcome) {
      HistoryOutcome.bought => [
          'From ${e.otherPerson.isEmpty ? 'the seller' : e.otherPerson}${e.isSameUnit || e.unitLabel.isEmpty ? '' : ', ${e.unitLabel}'}',
          date,
        ].join(' · '),
      HistoryOutcome.sold => 'To ${e.otherPerson.isEmpty ? 'the buyer' : e.otherPerson} · $date',
      HistoryOutcome.expired => 'Unsold at move-out · $date',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final e = entry;
    final done = e.ending == HistoryEnding.completed;
    final icon = switch (e.outcome) {
      HistoryOutcome.bought => Icons.shopping_bag_outlined,
      HistoryOutcome.sold => Icons.sell_outlined,
      HistoryOutcome.expired => Icons.event_busy_outlined,
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ExcludeSemantics(child: Icon(icon, color: theme.colorScheme.primary)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.itemTitle, style: theme.textTheme.titleMedium),
                  Text(line(e), style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(e.amountCents == 0 ? 'Free' : MoneyUtils.format(e.amountCents), style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: done ? theme.colorScheme.primaryContainer : theme.colorScheme.tertiaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    e.ending.label,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: done ? theme.colorScheme.onPrimaryContainer : theme.colorScheme.onTertiaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
