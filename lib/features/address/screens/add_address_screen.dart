import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/utils/time_formatter.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../data/models/handoff.dart';
import '../../../data/models/unit.dart';
import '../../auth/controllers/auth_controller.dart';
import '../controllers/address_controller.dart';

/// Wireframe 03. Street address, unit, and move date for either role (US-2, FR-5, FR-6).
///
/// Needs an [AddressController] above it in the tree.
class AddAddressScreen extends StatefulWidget {
  /// Creates the address form screen.
  const AddAddressScreen({super.key});

  @override
  State<AddAddressScreen> createState() => _AddAddressScreenState();
}

class _AddAddressScreenState extends State<AddAddressScreen> {
  final TextEditingController _street = TextEditingController();

  @override
  void dispose() {
    _street.dispose();
    super.dispose();
  }

  Future<void> _pickDay(AddressController form) async {
    final first = form.firstAllowedDay;
    final picked = await showDatePicker(
      context: context,
      initialDate: form.moveDay ?? first,
      firstDate: first,
      lastDate: DateTime(first.year + 2, first.month, first.day),
      helpText: form.role == HandoffRole.movingOut ? 'Move-out date' : 'Move-in date',
    );
    if (picked != null) form.setMoveDay(picked);
  }

  Future<void> _pickTime(AddressController form) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: form.moveHour, minute: form.moveMinute),
      helpText: 'Move-out time (Boston)',
    );
    if (picked != null) form.setMoveTime(picked.hour, picked.minute);
  }

  Future<void> _submit(AddressController form) async {
    final user = context.read<AuthController>().user;
    if (user == null) return;
    FocusScope.of(context).unfocus();
    await form.submit(user.id);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final form = context.watch<AddressController>();
    final movingOut = form.role == HandoffRole.movingOut;
    final result = form.result;

    return Scaffold(
      appBar: AppBar(title: const Text('Add address')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(movingOut ? "I'm moving out" : "I'm moving in", style: theme.textTheme.titleLarge),
                  ),
                ),
                if (result == null)
                  TextButton(
                    onPressed: form.busy ? null : form.changeRole,
                    child: Semantics(
                      label: movingOut ? "Change to I'm moving in" : "Change to I'm moving out",
                      excludeSemantics: true,
                      child: const Text('Change'),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _StreetField(controller: _street, form: form, enabled: result == null),
            const SizedBox(height: 16),
            TextField(
              enabled: result == null,
              textCapitalization: TextCapitalization.characters,
              onChanged: form.setUnit,
              decoration: InputDecoration(
                labelText: 'Apt / Unit',
                hintText: 'As written on your lease, like Apt #2',
                helperText: form.savedAs,
                helperStyle: TextStyle(color: theme.colorScheme.primary),
              ),
            ),
            const SizedBox(height: 16),
            _DateRow(
              label: movingOut ? 'Move-out date' : 'Move-in date',
              value: form.moveDay == null ? 'Pick a date' : DateFormat('MMM d, y').format(form.moveDay!),
              onTap: result == null ? () => _pickDay(form) : null,
            ),
            if (movingOut) ...[
              const SizedBox(height: 12),
              _DateRow(
                label: 'Move-out time (Boston)',
                value: DateFormat('h:mm a').format(DateTime(2000, 1, 1, form.moveHour, form.moveMinute)),
                onTap: result == null ? () => _pickTime(form) : null,
              ),
              const SizedBox(height: 4),
              Text(
                'Unsold items are removed at this time, and buyers must confirm before it.',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
            if (form.error != null) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(form.error!.message,
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error)),
              ),
            ],
            const SizedBox(height: 24),
            if (result == null)
              PrimaryButton(
                label: 'Continue',
                loading: form.busy,
                onPressed: form.canSubmit ? () => _submit(form) : null,
              )
            else
              _JoinedSection(result: result, movingOut: movingOut),
          ],
        ),
      ),
    );
  }
}

class _StreetField extends StatelessWidget {
  const _StreetField({required this.controller, required this.form, required this.enabled});

  final TextEditingController controller;
  final AddressController form;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final address = form.address;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: controller,
          enabled: enabled,
          textCapitalization: TextCapitalization.words,
          onChanged: form.search,
          decoration: InputDecoration(
            labelText: 'Street address',
            hintText: 'Start typing, like 242 Mission Hill Ave',
            suffixIcon: form.searching
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : address != null
                    ? Icon(Icons.check_circle, color: theme.colorScheme.primary, semanticLabel: 'Address found')
                    : null,
            helperText: address?.displayAddress,
          ),
        ),
        for (final p in form.predictions)
          Card(
            margin: const EdgeInsets.only(top: 6),
            child: ListTile(
              minTileHeight: 56,
              leading: const Icon(Icons.place_outlined),
              title: Text(p.mainText),
              subtitle: p.secondaryText.isEmpty ? null : Text(p.secondaryText),
              onTap: () {
                controller.text = p.fullText;
                FocusScope.of(context).unfocus();
                form.selectPrediction(p);
              },
            ),
          ),
      ],
    );
  }
}

class _DateRow extends StatelessWidget {
  const _DateRow({required this.label, required this.value, required this.onTap});

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        isEmpty: false,
        decoration: InputDecoration(
          labelText: label,
          enabled: onTap != null,
          suffixIcon: const Icon(Icons.calendar_today_outlined),
        ),
        child: Text(value),
      ),
    );
  }
}

/// Shown after joining: the result message, every unit at the address with its
/// item count, and the next step (wireframe 03).
class _JoinedSection extends StatelessWidget {
  const _JoinedSection({required this.result, required this.movingOut});

  final JoinResult result;
  final bool movingOut;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = result.totalAvailableItems;
    final message = result.addressCreated
        ? "You're the first at this address on Handoff. You've been added to ${result.unit.displayLabel}."
        : total == 0
            ? "This address is on Handoff. You've been added to ${result.unit.displayLabel}, alongside any roommates."
            : 'This address is on Handoff. $total ${total == 1 ? 'item is' : 'items are'} listed across '
                '${result.unitsWithItems} ${result.unitsWithItems == 1 ? 'unit' : 'units'}.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Card(
            color: theme.colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(message, style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onPrimaryContainer)),
            ),
          ),
        ),
        if (movingOut) ...[
          const SizedBox(height: 8),
          Text(
            'Moving out ${TimeFormatter.formatBostonDate(result.handoff.moveDate, withTime: true)} Boston.',
            style: theme.textTheme.bodyMedium,
          ),
        ],
        const SizedBox(height: 20),
        Semantics(header: true, child: Text('Items at this address', style: theme.textTheme.titleMedium)),
        const SizedBox(height: 8),
        for (final unit in result.unitsAtAddress) _UnitTile(unit: unit),
        const SizedBox(height: 20),
        if (movingOut)
          PrimaryButton(label: 'Add your first item', onPressed: () => context.go(Routes.newItemFor(result.handoff.id)))
        else
          PrimaryButton(
            label: total == 0 ? 'Go to Browse' : 'See all $total items',
            onPressed: () => context.go(Routes.browse),
          ),
        const SizedBox(height: 8),
        TextButton(onPressed: () => context.go(Routes.home), child: const Text('Back to Home')),
      ],
    );
  }
}

class _UnitTile extends StatelessWidget {
  const _UnitTile({required this.unit});

  final UnitSummary unit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = unit.availableItemCount;
    final items = '$count ${count == 1 ? 'item' : 'items'}';
    final detail = unit.isOwnUnit ? '$items. They stay in your room' : '$items. Carry within the building';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        minTileHeight: 56,
        title: Row(
          children: [
            Text(unit.displayLabel),
            if (unit.isOwnUnit) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: theme.colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text('Your unit',
                    style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSecondaryContainer)),
              ),
            ],
          ],
        ),
        subtitle: Text(detail),
      ),
    );
  }
}
