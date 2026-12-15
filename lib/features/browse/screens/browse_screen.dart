import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/item_photo.dart';
import '../../../data/models/browse_sort.dart';
import '../../../data/models/handoff.dart';
import '../../../data/models/item.dart';
import '../../../services/maps_service.dart';
import '../controllers/browse_controller.dart';
import '../controllers/building_map_controller.dart';
import 'building_map_view.dart';
import 'sort_sheet.dart';

/// Wireframe 05. Items from every unit at the address the user is moving into,
/// with search, unit filters, and sorting (FR-13, FR-17, FR-41). The List / Map
/// switch shows the building on a map instead (FR-40, [BuildingMapView]).
///
/// Needs a [BrowseController] above it, and a [MapsService] for the map.
class BrowseScreen extends StatefulWidget {
  /// Creates the Browse screen.
  const BrowseScreen({super.key});

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openSort(BrowseController browse) async {
    final result = await SortSheet.show(
      context,
      options: browseSortOptions,
      field: browse.sort.field,
      order: browse.sort.order,
      remember: browse.rememberSort,
    );
    if (result == null) return;
    await browse.changeSort(BrowseSort(result.field, result.order), remember: result.remember);
  }

  Future<void> _pickAddress(BrowseController browse) async {
    final picked = await showModalBottomSheet<Handoff>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final h in browse.handoffs)
              ListTile(
                leading: const Icon(Icons.place_outlined),
                title: Text(h.addressLabel),
                subtitle: Text(h.unitLabel),
                trailing: h.id == browse.handoff?.id ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(context, h),
              ),
          ],
        ),
      ),
    );
    if (picked != null) {
      _search.clear();
      browse.search('');
      browse.selectHandoff(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final browse = context.watch<BrowseController>();
    final theme = Theme.of(context);

    if (browse.needsAddress) return const _NoAddress();

    final handoff = browse.handoff;
    final items = browse.items;
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              sliver: SliverList.list(
                children: [
                  // Wraps at large text sizes instead of overflowing (NFR-6).
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      Semantics(header: true, child: Text('Browse', style: theme.textTheme.headlineMedium)),
                      if (handoff != null) _ListMapSwitch(browse: browse),
                    ],
                  ),
                  if (handoff != null) ...[
                    const SizedBox(height: 4),
                    InkWell(
                      onTap: browse.handoffs.length > 1 ? () => _pickAddress(browse) : null,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Icon(Icons.place_outlined, size: 20, color: theme.colorScheme.primary),
                            const SizedBox(width: 4),
                            Flexible(child: Text(handoff.addressLabel, style: muted)),
                            if (browse.handoffs.length > 1)
                              Icon(Icons.expand_more, size: 20, semanticLabel: 'Change address', color: muted?.color),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (browse.showMap && handoff != null)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                sliver: SliverToBoxAdapter(
                  child: ChangeNotifierProvider(
                    key: ValueKey(handoff.addressId),
                    create: (context) =>
                        BuildingMapController(context.read<MapsService>(), addressId: handoff.addressId),
                    child: const BuildingMapView(),
                  ),
                ),
              )
            else ...[
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                sliver: SliverList.list(
                  children: [
                    const SizedBox(height: 12),
                    TextField(
                      controller: _search,
                      onChanged: browse.search,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Search beds, desks, lamps',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: browse.keyword.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear search',
                                icon: const Icon(Icons.close),
                                onPressed: () {
                                  _search.clear();
                                  browse.search('');
                                },
                              ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _UnitChips(browse: browse),
                    const SizedBox(height: 4),
                    // Wraps onto two lines at large text sizes instead of overflowing (NFR-6).
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            browse.loading ? '' : '${items.length} ${items.length == 1 ? 'item' : 'items'}',
                            style: muted,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => _openSort(browse),
                          iconAlignment: IconAlignment.end,
                          icon: const Icon(Icons.expand_more),
                          label: Text(browse.sort.label),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                  ],
                ),
              ),
              if (browse.error != null)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _Message(
                    text: browse.error!.message,
                    action: TextButton(onPressed: browse.retry, child: const Text('Try again')),
                  ),
                )
              else if (browse.loading)
                const SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator()))
              else if (items.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _Message(
                    text: browse.keyword.isNotEmpty || browse.unitId != null
                        ? 'No items match. Try another word or unit.'
                        : 'Nothing is listed at this address yet. Check back as people get ready to move out.',
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  sliver: SliverLayoutBuilder(
                    builder: (context, constraints) => SliverGrid.builder(
                      itemCount: items.length,
                      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 240,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        mainAxisExtent: BrowseItemCard.heightFor(
                          width: constraints.crossAxisExtent,
                          textScaler: MediaQuery.textScalerOf(context),
                        ),
                      ),
                      itemBuilder: (context, i) => BrowseItemCard(
                        item: items[i],
                        ownUnit: browse.isOwnUnit(items[i]),
                        onTap: () => context.push(Routes.browseItem(items[i].id, ownUnitId: browse.handoff?.unitId)),
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "List" or "Map" (FR-40).
class _ListMapSwitch extends StatelessWidget {
  const _ListMapSwitch({required this.browse});

  final BrowseController browse;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<bool>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(value: false, icon: Icon(Icons.grid_view), label: Text('List')),
        ButtonSegment(value: true, icon: Icon(Icons.map_outlined), label: Text('Map')),
      ],
      selected: {browse.showMap},
      onSelectionChanged: (selected) => browse.setShowMap(selected.first),
    );
  }
}

class _UnitChips extends StatelessWidget {
  const _UnitChips({required this.browse});

  final BrowseController browse;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ChoiceChip(
            label: const Text('All'),
            selected: browse.unitId == null,
            onSelected: (_) => browse.filterUnit(null),
          ),
          for (final u in browse.units) ...[
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text(u.isOwnUnit ? '${u.label} (yours)' : u.label),
              selected: browse.unitId == u.unitId,
              onSelected: (_) => browse.filterUnit(u.unitId),
            ),
          ],
        ],
      ),
    );
  }
}

/// One item on the Browse grid: photo, title, price, and which unit it's in.
class BrowseItemCard extends StatelessWidget {
  /// Creates a card for [item]. [ownUnit] tags it as in the buyer's unit.
  const BrowseItemCard({super.key, required this.item, required this.ownUnit, required this.onTap});

  /// The item shown on the card.
  final Item item;

  /// In the unit the buyer is moving into, so it stays in their room.
  final bool ownUnit;
  /// Called when the card is tapped, to open the item.
  final VoidCallback onTap;

  static const double _maxWidth = 240;
  static const double _spacing = 12;

  /// Card height for a grid [width] wide: a square photo plus room for the
  /// title, price, and tag at the current text size, so cards never overflow
  /// with large text (NFR-6).
  static double heightFor({required double width, required TextScaler textScaler}) {
    final columns = (width / (_maxWidth + _spacing)).ceil().clamp(1, 6);
    final cellWidth = (width - _spacing * (columns - 1)) / columns;
    final photo = cellWidth - 20;
    final scale = textScaler.scale(10) / 10;
    // Title (2 lines) and price; at large sizes the tag wraps below the price.
    final text = scale * 84 + (scale > 1.3 ? scale * 26 : 0);
    return photo + 20 + 12 + text;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tag = ownUnit ? 'Your unit' : item.unitLabel;
    return Semantics(
      button: true,
      label: '${item.title}, ${item.priceLabel}, $tag',
      excludeSemantics: true,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Square when there's room; shrinks rather than overflow if the text needs more space.
                Flexible(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: ItemPhoto(url: item.coverUrl),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(item.title, style: theme.textTheme.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(item.priceLabel, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    _Tag(text: tag, highlighted: ownUnit),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.highlighted});

  final String text;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = highlighted ? scheme.primaryContainer : scheme.surface;
    final foreground = highlighted ? scheme.onPrimaryContainer : scheme.onSurface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
        border: highlighted ? null : Border.all(color: scheme.outline.withValues(alpha: 0.5)),
      ),
      child: Text(text, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: foreground)),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(text, style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 8), action!],
        ],
      ),
    );
  }
}

/// Shown when the user isn't moving in anywhere, so there's no building to browse.
class _NoAddress extends StatelessWidget {
  const _NoAddress();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Semantics(header: true, child: Text('Browse', style: theme.textTheme.headlineMedium)),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Where are you moving in?', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text(
                      'Add the address and unit you are moving into to see what people there are leaving behind.',
                      style: theme.textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => context.push('${Routes.newHandoff}?role=${HandoffRole.movingIn.routeParam}'),
                      child: const Text("I'm moving in"),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
