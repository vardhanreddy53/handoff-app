import 'package:flutter/material.dart';

import '../../../core/widgets/primary_button.dart';
import '../../../data/models/browse_sort.dart';

/// One field in a [SortSheet], with the words for each direction.
class SortOption<F> {
  /// Creates a sort option for [field] with the words shown for it.
  const SortOption({
    required this.field,
    required this.label,
    required this.ascendingLabel,
    required this.descendingLabel,
    this.naturalOrder = SortOrder.ascending,
  });

  /// The field this option sorts by.
  final F field;

  /// "Price"
  final String label;

  /// "Low to high"
  final String ascendingLabel;

  /// "High to low"
  final String descendingLabel;

  /// The direction picked first when this field is chosen.
  final SortOrder naturalOrder;
}

/// What the user chose in a [SortSheet].
class SortSheetResult<F> {
  /// Creates the result of a [SortSheet].
  const SortSheetResult({required this.field, required this.order, required this.remember});

  /// The field the user picked.
  final F field;
  /// The direction the user picked.
  final SortOrder order;
  /// Whether the user wants this sort remembered (FR-17).
  final bool remember;
}

/// Wireframe 13. Pick a sort field and direction, and whether to remember it (FR-17).
///
/// Generic so Requests can reuse it with its own fields (amount, newest, unit).
/// Returns null if the user closes it without applying.
class SortSheet<F> extends StatefulWidget {
  /// Creates the sheet with [field], [order], and [remember] picked at the start.
  const SortSheet({
    super.key,
    required this.options,
    required this.field,
    required this.order,
    required this.remember,
    this.title = 'Sort by',
  });

  /// The fields the user can sort by.
  final List<SortOption<F>> options;
  /// The field picked when the sheet opens.
  final F field;
  /// The direction picked when the sheet opens.
  final SortOrder order;
  /// Whether "remember" is turned on when the sheet opens.
  final bool remember;
  /// The heading at the top of the sheet.
  final String title;

  /// Opens the sheet as a bottom sheet and returns what the user applied,
  /// or null if they closed it.
  static Future<SortSheetResult<F>?> show<F>(
    BuildContext context, {
    required List<SortOption<F>> options,
    required F field,
    required SortOrder order,
    required bool remember,
    String title = 'Sort by',
  }) {
    return showModalBottomSheet<SortSheetResult<F>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => SortSheet<F>(options: options, field: field, order: order, remember: remember, title: title),
    );
  }

  @override
  State<SortSheet<F>> createState() => _SortSheetState<F>();
}

class _SortSheetState<F> extends State<SortSheet<F>> {
  late F _field = widget.field;
  late SortOrder _order = widget.order;
  late bool _remember = widget.remember;

  SortOption<F> get _selected => widget.options.firstWhere((o) => o.field == _field);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final option = _selected;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(header: true, child: Text(widget.title, style: theme.textTheme.titleLarge)),
            const SizedBox(height: 8),
            RadioGroup<F>(
              groupValue: _field,
              onChanged: (field) {
                if (field == null) return;
                setState(() {
                  _field = field;
                  _order = widget.options.firstWhere((o) => o.field == field).naturalOrder;
                });
              },
              child: Column(
                children: [
                  for (final o in widget.options)
                    RadioListTile<F>(contentPadding: EdgeInsets.zero, value: o.field, title: Text(o.label)),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text('Order', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<SortOrder>(
              segments: [
                ButtonSegment(value: SortOrder.ascending, label: Text(option.ascendingLabel)),
                ButtonSegment(value: SortOrder.descending, label: Text(option.descendingLabel)),
              ],
              selected: {_order},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => _order = s.first),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Remember my choice'),
              subtitle: const Text('Use this order every time you open the app.'),
              value: _remember,
              onChanged: (v) => setState(() => _remember = v),
            ),
            const SizedBox(height: 12),
            PrimaryButton(
              label: 'Apply',
              onPressed: () => Navigator.pop(
                context,
                SortSheetResult<F>(field: _field, order: _order, remember: _remember),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The Browse fields (price, date listed, move-out date, unit) for [SortSheet].
final List<SortOption<BrowseSortField>> browseSortOptions = [
  for (final f in BrowseSortField.values)
    SortOption(
      field: f,
      label: f.label,
      ascendingLabel: switch (f) {
        BrowseSortField.price => 'Low to high',
        BrowseSortField.dateListed => 'Oldest first',
        BrowseSortField.moveOutDate => 'Soonest first',
        BrowseSortField.unit => 'Low to high',
      },
      descendingLabel: switch (f) {
        BrowseSortField.price => 'High to low',
        BrowseSortField.dateListed => 'Newest first',
        BrowseSortField.moveOutDate => 'Latest first',
        BrowseSortField.unit => 'High to low',
      },
      naturalOrder: f.naturalOrder,
    ),
];
