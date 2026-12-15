import 'package:flutter/material.dart';

import '../../../core/utils/money_utils.dart';
import '../../../data/models/ai_draft.dart';
import '../../../data/models/item.dart';

/// Title, category, condition, description, and price for one item. Used on
/// Review listing (wireframe 04) and on the seller's item page (FR-9 to FR-11).
/// Choosing the Other category shows a box for what kind of item it is.
///
/// With [highlightAi], every field the AI filled in is yellow until the seller
/// taps "Looks right" or edits it, and unsure fields say "Not sure" (FR-9).
/// Changes go through [onChanged], which applies them to the item.
///
/// Give it an `ObjectKey(item)` so the fields reset when the item is replaced.
class ItemDetailsForm extends StatefulWidget {
  /// Creates the form for [item].
  const ItemDetailsForm({
    super.key,
    required this.item,
    required this.onChanged,
    this.highlightAi = false,
    this.enabled = true,
  });

  /// The item whose fields are shown.
  final Item item;
  /// Called with each change the seller makes. The caller applies it to the item.
  final void Function(void Function(Item item) change) onChanged;
  /// Whether to highlight the fields the AI filled in until they are checked.
  final bool highlightAi;
  /// Whether the seller can edit the fields.
  final bool enabled;

  @override
  State<ItemDetailsForm> createState() => _ItemDetailsFormState();
}

class _ItemDetailsFormState extends State<ItemDetailsForm> {
  late final TextEditingController _title;
  late final TextEditingController _description;
  late final TextEditingController _price;
  late final TextEditingController _otherCategory;
  final FocusNode _otherCategoryFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _title = TextEditingController(text: item.title);
    _description = TextEditingController(text: item.description);
    _price = TextEditingController(text: item.isFree ? '' : MoneyUtils.toInput(item.priceCents));
    _otherCategory = TextEditingController(text: item.otherCategory);
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _price.dispose();
    _otherCategory.dispose();
    _otherCategoryFocus.dispose();
    super.dispose();
  }

  /// The AI field to highlight, or null when it's checked or there is no draft.
  AiField? _pending(String name) {
    final draft = widget.item.aiDraft;
    if (!widget.highlightAi || draft == null || draft.recognitionFailed) return null;
    final field = draft.field(name);
    return (field == null || field.confirmed) ? null : field;
  }

  void _setCategory(ItemCategory category) {
    if (category == ItemCategory.other) {
      // Straight to the box, so the seller can say what it is.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _otherCategoryFocus.requestFocus();
      });
    } else {
      _otherCategory.clear();
    }
    widget.onChanged((i) => i.setCategory(category));
  }

  void _setPrice(String text) {
    final cents = MoneyUtils.parseDollars(text);
    widget.onChanged((item) => item.updatePrice(cents));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = widget.item;
    final enabled = widget.enabled;
    final priceInvalid = !item.isFree && _price.text.trim().isNotEmpty && MoneyUtils.parseDollars(_price.text) == null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AiTextField(
          label: 'Title',
          controller: _title,
          field: _pending(AiDraft.titleField),
          enabled: enabled,
          maxLength: Item.maxTitleLength,
          onChanged: (v) => widget.onChanged((i) => i.setTitle(v)),
          onConfirm: () => widget.onChanged((i) => i.confirmField(AiDraft.titleField)),
        ),
        const SizedBox(height: 12),
        _CategoryField(
          value: item.category,
          field: _pending(AiDraft.categoryField),
          enabled: enabled,
          onChanged: _setCategory,
          onConfirm: () => widget.onChanged((i) => i.confirmField(AiDraft.categoryField)),
        ),
        if (item.category == ItemCategory.other) ...[
          const SizedBox(height: 12),
          const _Label(text: 'What kind of item is it?'),
          const SizedBox(height: 8),
          TextField(
            controller: _otherCategory,
            focusNode: _otherCategoryFocus,
            enabled: enabled,
            maxLength: Item.maxOtherCategoryLength,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(hintText: 'For example: Bike, Printer, or Rug', counterText: ''),
            onChanged: (v) => widget.onChanged((i) => i.setOtherCategory(v)),
          ),
        ],
        const SizedBox(height: 16),
        _Label(text: 'Condition'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in ItemCondition.values)
              ChoiceChip(
                label: Text(c.label),
                selected: item.condition == c,
                onSelected: enabled ? (_) => widget.onChanged((i) => i.setCondition(c)) : null,
              ),
          ],
        ),
        const SizedBox(height: 16),
        _AiTextField(
          label: 'Description',
          controller: _description,
          field: _pending(AiDraft.descriptionField),
          enabled: enabled,
          maxLength: Item.maxDescriptionLength,
          minLines: 2,
          maxLines: 5,
          onChanged: (v) => widget.onChanged((i) => i.setDescription(v)),
          onConfirm: () => widget.onChanged((i) => i.confirmField(AiDraft.descriptionField)),
        ),
        const SizedBox(height: 12),
        _Label(text: 'Price'),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: _price,
                enabled: enabled && !item.isFree,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  prefixText: r'$ ',
                  hintText: item.isFree ? 'Free' : '0',
                  errorText: priceInvalid ? 'Enter a price like 40 or 12.50.' : null,
                ),
                onChanged: _setPrice,
              ),
            ),
            const SizedBox(width: 12),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: MergeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Free', style: theme.textTheme.bodyLarge),
                    Switch(
                      value: item.isFree,
                      onChanged: enabled
                          ? (free) {
                              if (free) _price.clear();
                              widget.onChanged((i) => i.setFree(free));
                            }
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'You set the price. Handoff never suggests one.',
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label({required this.text, this.unsure = false});

  final String text;
  final bool unsure;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(text, style: theme.textTheme.titleSmall),
        if (unsure)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: theme.colorScheme.tertiaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'Not sure',
              style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onTertiaryContainer),
            ),
          ),
      ],
    );
  }
}

/// "Looks right": keeps the AI's value and clears the highlight.
class _LooksRight extends StatelessWidget {
  const _LooksRight({required this.fieldName, required this.onPressed});

  final String fieldName;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: '$fieldName looks right',
      button: true,
      excludeSemantics: true,
      child: TextButton.icon(
        onPressed: onPressed,
        style: TextButton.styleFrom(foregroundColor: scheme.onTertiaryContainer),
        icon: const Icon(Icons.check, size: 18),
        label: const Text('Looks right'),
      ),
    );
  }
}

/// Yellow fill while [field] is unchecked (FR-9).
InputDecoration _aiDecoration(BuildContext context, {required AiField? field}) {
  final scheme = Theme.of(context).colorScheme;
  if (field == null) return const InputDecoration();
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: scheme.onTertiaryContainer.withValues(alpha: 0.5)),
  );
  return InputDecoration(
    filled: true,
    fillColor: scheme.tertiaryContainer,
    enabledBorder: border,
    border: border,
  );
}

class _AiTextField extends StatelessWidget {
  const _AiTextField({
    required this.label,
    required this.controller,
    required this.field,
    required this.enabled,
    required this.maxLength,
    required this.onChanged,
    required this.onConfirm,
    this.minLines,
    this.maxLines = 1,
  });

  final String label;
  final TextEditingController controller;
  final AiField? field;
  final bool enabled;
  final int maxLength;
  final ValueChanged<String> onChanged;
  final VoidCallback onConfirm;
  final int? minLines;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final highlighted = field != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Label(text: label, unsure: field?.isUnsure() ?? false),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          enabled: enabled,
          minLines: minLines,
          maxLines: maxLines,
          maxLength: maxLength,
          textCapitalization: TextCapitalization.sentences,
          style: highlighted ? TextStyle(color: theme.colorScheme.onTertiaryContainer) : null,
          decoration: _aiDecoration(context, field: field).copyWith(
            hintText: label == 'Title' ? 'For example: Desk lamp' : 'What it is, size, and any wear',
            counterText: '',
          ),
          onChanged: onChanged,
        ),
        if (highlighted)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: _LooksRight(fieldName: label, onPressed: enabled ? onConfirm : null),
          ),
      ],
    );
  }
}

class _CategoryField extends StatelessWidget {
  const _CategoryField({
    required this.value,
    required this.field,
    required this.enabled,
    required this.onChanged,
    required this.onConfirm,
  });

  final ItemCategory? value;
  final AiField? field;
  final bool enabled;
  final ValueChanged<ItemCategory> onChanged;
  final VoidCallback onConfirm;

  Future<void> _pick(BuildContext context) async {
    final picked = await showModalBottomSheet<ItemCategory>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
          child: RadioGroup<ItemCategory>(
            groupValue: value,
            onChanged: (c) => Navigator.pop(context, c),
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final c in ItemCategory.values) RadioListTile<ItemCategory>(value: c, title: Text(c.label)),
              ],
            ),
          ),
        ),
      ),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final highlighted = field != null;
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Label(text: 'Category', unsure: field?.isUnsure() ?? false),
        const SizedBox(height: 8),
        Semantics(
          // Its own node, so screen readers can reach it once the AI highlight is gone.
          container: true,
          button: true,
          label: 'Category, ${value?.label ?? 'not set'}',
          hint: 'Choose a category',
          excludeSemantics: true,
          child: InkWell(
            onTap: enabled ? () => _pick(context) : null,
            borderRadius: BorderRadius.circular(12),
            child: InputDecorator(
              isEmpty: value == null,
              decoration: _aiDecoration(context, field: field).copyWith(
                hintText: 'Choose a category',
                enabled: enabled,
                suffixIcon: const Icon(Icons.expand_more),
              ),
              child: Text(
                value?.label ?? '',
                style: theme.textTheme.bodyLarge?.copyWith(color: highlighted ? scheme.onTertiaryContainer : null),
              ),
            ),
          ),
        ),
        if (highlighted)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: _LooksRight(fieldName: 'Category', onPressed: enabled ? onConfirm : null),
          ),
      ],
    );
  }
}
