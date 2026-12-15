import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/utils/time_formatter.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../../core/widgets/item_photo.dart';
import '../../../data/models/item.dart';
import '../../../data/models/report.dart';
import '../../../data/models/request.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../chat/widgets/message_button.dart';
import '../../requests/controllers/buyer_request_controller.dart';
import '../../requests/widgets/my_request_panel.dart';
import '../controllers/item_detail_controller.dart';

/// Wireframe 06. Photos, title, price, condition, unit, seller, and what the
/// buyer can do next (FR-14, FR-12).
///
/// Buy and Offer a price open the request sheet, and the buyer's request
/// shows at the bottom once sent (FR-15, [MyRequestPanel]). Message opens the
/// chat with the seller (FR-36). The buyer an item is held for still sees it
/// here; buyers in line see their place instead. The flag in the app bar
/// reports the listing, which hides it until it is reviewed (FR-31). Needs an
/// [ItemDetailController] and a [BuyerRequestController] above it.
class ItemDetailScreen extends StatelessWidget {
  /// Creates the item screen. [ownUnitId] is the unit the buyer is moving into.
  const ItemDetailScreen({super.key, required this.ownUnitId});

  /// The unit the buyer is moving into, to tag items that stay in their room.
  final String? ownUnitId;

  Future<void> _askForPhotos(BuildContext context, ItemDetailController detail) async {
    final note = await showDialog<String>(context: context, builder: (_) => const _PhotoNoteDialog());
    if (note == null || !context.mounted) return;
    final ok = await detail.askForMorePhotos(note: note);
    if (!context.mounted) return;
    final sellerName = detail.seller?.name.split(' ').first ?? 'The seller';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok
            ? "Asked for more photos. We'll tell you when $sellerName adds them."
            : detail.error?.message ?? "We couldn't send that. Try again."),
      ),
    );
  }

  Future<void> _report(BuildContext context, ItemDetailController detail) async {
    final result = await showModalBottomSheet<ReportSheetResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const ReportSheet(),
    );
    if (result == null || !context.mounted) return;
    final ok = await detail.report(result.reason, details: result.details);
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    if (ok) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Thanks for reporting. This listing is hidden while we review it.')),
      );
      // The listing is hidden now, so there's nothing left to show here.
      if (context.canPop()) context.pop();
    } else {
      messenger.showSnackBar(SnackBar(content: Text(detail.error?.message ?? "We couldn't send your report.")));
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = context.watch<ItemDetailController>();
    final theme = Theme.of(context);
    final item = detail.item;

    if (detail.loading) {
      return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
    }
    if (detail.gone || item == null) {
      final mine = context.watch<BuyerRequestController>().request;
      // The item is held for someone else, so the rules hide it, but this buyer is in line (FR-19).
      if (mine != null && mine.status == RequestStatus.queued) return _InLineView(request: mine);
      // Normally the buyer it was accepted for still sees the item ([ItemDetailController.heldForMe]).
      // This covers a read that failed anyway.
      final dealId = mine?.dealId;
      if (dealId != null && (mine!.status == RequestStatus.accepted || mine.status == RequestStatus.confirmed)) {
        return Scaffold(
          appBar: AppBar(),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Your request was accepted.', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text('The item is held for you.', style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: () => context.push(Routes.deal(dealId)), child: const Text('Open your deal')),
                ],
              ),
            ),
          ),
        );
      }
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('This item is no longer available.', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Text('It may have been sold or taken down.', style: theme.textTheme.bodyLarge),
                const SizedBox(height: 16),
                FilledButton(onPressed: () => context.pop(), child: const Text('Back to Browse')),
              ],
            ),
          ),
        ),
      );
    }

    final seller = detail.seller;
    final sellerName = seller?.name ?? 'Seller';
    final sellerFirst = sellerName.split(' ').first;
    final ownUnit = item.unitId == ownUnitId;
    final buyer = context.watch<AuthController>().user;
    final timeZone = buyer?.timeZone ?? '';
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (detail.canReport)
            IconButton(
              tooltip: 'Report this listing',
              onPressed: detail.reporting ? null : () => _report(context, detail),
              icon: const Icon(Icons.flag_outlined),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            _PhotoCarousel(item: item),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Semantics(header: true, child: Text(item.title, style: theme.textTheme.headlineSmall)),
                ),
                const SizedBox(width: 12),
                Text(
                  item.priceLabel,
                  style: theme.textTheme.headlineSmall?.copyWith(color: theme.colorScheme.primary),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                // What the seller typed for Other ("Bike"), or the category name.
                if (item.categoryLabel.isNotEmpty) Chip(label: Text(item.categoryLabel)),
                if (item.condition != null) Chip(label: Text('${item.condition!.label} condition')),
                Chip(
                  label: Text(ownUnit ? 'In your unit' : '${item.unitLabel}. Carry within the building'),
                  backgroundColor: ownUnit ? theme.colorScheme.primaryContainer : null,
                ),
              ],
            ),
            if (item.description.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(item.description.trim(), style: theme.textTheme.bodyLarge),
            ],
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    InitialsAvatar(name: sellerName, radius: 24),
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
                              Text(sellerName, style: theme.textTheme.titleMedium),
                              if (seller?.verified ?? false)
                                Text(
                                  'Verified Northeastern',
                                  style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.primary),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          // NFR-8: Boston time, plus the buyer's own time when it differs.
                          Text('Moving out ${TimeFormatter.formatDual(item.expiresAt, timeZone)}', style: muted),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (!detail.isOwnListing)
              Row(
                children: [
                  Expanded(
                    // Before or after sending a request (US-8). Waits for the seller's name, which the chat keeps.
                    child: MessageButton(
                      label: 'Message $sellerFirst',
                      enabled: seller != null && buyer != null,
                      start: (chats) => chats.startAsBuyer(
                        item: item,
                        buyerId: buyer!.id,
                        buyerName: buyer.name,
                        sellerName: sellerName,
                      ),
                    ),
                  ),
                  // Photos can be asked for only while the item is listed (FR-12).
                  if (!detail.heldForMe) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: detail.askedForPhotos || detail.asking ? null : () => _askForPhotos(context, detail),
                        icon: Icon(detail.askedForPhotos ? Icons.check : Icons.photo_camera_outlined),
                        label: Text(detail.askedForPhotos ? 'Photos asked' : 'More photos'),
                      ),
                    ),
                  ],
                ],
              ),
          ],
        ),
      ),
      bottomNavigationBar: detail.isOwnListing
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: MyRequestPanel(item: item, sellerFirstName: seller == null ? '' : sellerFirst),
              ),
            ),
    );
  }
}

/// What the report sheet returns.
class ReportSheetResult {
  /// Creates a result with the chosen [reason] and optional [details].
  const ReportSheetResult(this.reason, this.details);

  /// Why the user is reporting the listing.
  final ReportReason reason;
  /// What the user wrote about the problem, or null if they wrote nothing.
  final String? details;
}

/// "Report this listing" (FR-31): a reason, optional details (needed for
/// "Something else"), and what happens next, said plainly before sending.
class ReportSheet extends StatefulWidget {
  /// Creates the report sheet.
  const ReportSheet({super.key});

  @override
  State<ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<ReportSheet> {
  final TextEditingController _details = TextEditingController();
  ReportReason? _reason;

  @override
  void initState() {
    super.initState();
    _details.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  bool get _ready => _reason != null && (_reason != ReportReason.other || _details.text.trim().isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final other = _reason == ReportReason.other;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(header: true, child: Text('Report this listing', style: theme.textTheme.titleLarge)),
              const SizedBox(height: 4),
              Text(
                "It's hidden from everyone while we review it. The seller won't see who reported it.",
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              RadioGroup<ReportReason>(
                groupValue: _reason,
                onChanged: (reason) => setState(() => _reason = reason),
                child: Column(
                  children: [
                    for (final reason in ReportReason.values)
                      RadioListTile<ReportReason>(
                        contentPadding: EdgeInsets.zero,
                        value: reason,
                        title: Text(reason.label),
                      ),
                  ],
                ),
              ),
              TextField(
                controller: _details,
                maxLength: Report.maxDetailsLength,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: other ? "What's wrong?" : 'Anything else? (optional)',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _ready
                          ? () => Navigator.pop(
                                context,
                                ReportSheetResult(_reason!, _details.text.trim().isEmpty ? null : _details.text.trim()),
                              )
                          : null,
                      child: const Text('Report'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// For a buyer waiting in line (FR-19): the item is held for someone else, so
/// it can't be shown, but the buyer sees their place and can leave the line.
class _InLineView extends StatelessWidget {
  const _InLineView({required this.request});

  final Request request;

  Future<void> _withdraw(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave the line?'),
        content: const Text('Your request is withdrawn. You can send a new one if the item is listed again.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Stay in line')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Leave the line')),
        ],
      ),
    );
    if (confirmed == true && context.mounted) await context.read<BuyerRequestController>().withdraw();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mine = context.watch<BuyerRequestController>();
    final position = request.queuePosition;
    final place = position == null || position == 1 ? "You're next in line" : "You're number $position in line";

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox.square(dimension: 72, child: ItemPhoto(url: request.itemPhotoUrl)),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Semantics(header: true, child: Text(request.itemTitle, style: theme.textTheme.titleLarge)),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Semantics(liveRegion: true, child: Text(place, style: theme.textTheme.titleMedium)),
            const SizedBox(height: 8),
            Text(
              'The seller accepted someone else first. If that deal falls through, your request is open '
              "again and the seller can pick it. We'll tell you.",
              style: theme.textTheme.bodyLarge,
            ),
            if (mine.error != null) ...[
              const SizedBox(height: 12),
              Text(mine.error!.message, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 20),
            OutlinedButton(
              onPressed: mine.busy ? null : () => _withdraw(context),
              child: const Text('Leave the line'),
            ),
          ],
        ),
      ),
    );
  }
}

/// The item's photos, swipeable, with dots for which one is showing.
class _PhotoCarousel extends StatefulWidget {
  const _PhotoCarousel({required this.item});

  final Item item;

  @override
  State<_PhotoCarousel> createState() => _PhotoCarouselState();
}

class _PhotoCarouselState extends State<_PhotoCarousel> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final photos = widget.item.sortedPhotos;
    final scheme = Theme.of(context).colorScheme;
    final count = photos.isEmpty ? 1 : photos.length;
    return Column(
      children: [
        AspectRatio(
          aspectRatio: 4 / 3,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: PageView.builder(
              itemCount: count,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) => ItemPhoto(
                url: photos.isEmpty ? null : photos[i].url,
                semanticLabel: 'Photo ${i + 1} of $count of ${widget.item.title}',
              ),
            ),
          ),
        ),
        if (count > 1) ...[
          const SizedBox(height: 8),
          ExcludeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < count; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == _index ? 18 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: i == _index ? scheme.primary : scheme.outline.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Optional note for "More photos", like "the back of the desk". Returns null on cancel.
class _PhotoNoteDialog extends StatefulWidget {
  const _PhotoNoteDialog();

  @override
  State<_PhotoNoteDialog> createState() => _PhotoNoteDialogState();
}

class _PhotoNoteDialogState extends State<_PhotoNoteDialog> {
  final TextEditingController _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ask for more photos'),
      content: TextField(
        controller: _note,
        maxLength: 200,
        maxLines: 3,
        minLines: 1,
        decoration: const InputDecoration(
          labelText: 'What would you like to see? (optional)',
          hintText: 'For example: the back of the desk',
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(context, _note.text), child: const Text('Send')),
      ],
    );
  }
}
