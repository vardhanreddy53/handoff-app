import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/primary_button.dart';
import '../controllers/listing_controller.dart';
import 'photo_capture_screen.dart';
import 'recognition_failed_screen.dart';
import 'review_draft_screen.dart';

/// Adding one item, from photos to published (SRS Part 2 flowchart). Shows the
/// screen for the current [ListingStep], and asks before leaving so photos and
/// drafts are never lost by accident (NFR-10).
class ListingFlowScreen extends StatelessWidget {
  /// Creates the listing flow. Needs a [ListingController] above it.
  const ListingFlowScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final listing = context.watch<ListingController>();
    final screen = switch (listing.step) {
      ListingStep.loading => Scaffold(appBar: AppBar(), body: const LoadingView()),
      ListingStep.unavailable => Scaffold(
          appBar: AppBar(),
          body: ErrorRetryView(
            message: listing.error?.message ?? "We couldn't open this item.",
            secondaryAction: TextButton(onPressed: () => _leave(context), child: const Text('Back to My items')),
          ),
        ),
      ListingStep.photos => const PhotoCaptureScreen(),
      ListingStep.failed => const RecognitionFailedScreen(),
      ListingStep.review => const ReviewDraftScreen(),
      ListingStep.published => const _PublishedView(),
    };

    return PopScope(
      canPop: !listing.hasUnsavedWork,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave(context, listing);
      },
      child: screen,
    );
  }

  static void _leave(BuildContext context) => context.go(Routes.myItemsTab(selling: true));

  static Future<void> _confirmLeave(BuildContext context, ListingController listing) async {
    if (listing.busy) return;
    final hasDraft = listing.item?.isDraft ?? false;
    final choice = await showDialog<_LeaveChoice>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(hasDraft ? 'Keep this draft?' : 'Leave without saving?'),
        content: Text(
          hasDraft
              ? 'You can finish it later from My items. Buyers see it only after you publish.'
              : "Your photos haven't been saved yet.",
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Stay')),
          TextButton(
            onPressed: () => Navigator.pop(context, _LeaveChoice.discard),
            child: Text(hasDraft ? 'Delete draft' : 'Leave'),
          ),
          if (hasDraft)
            TextButton(onPressed: () => Navigator.pop(context, _LeaveChoice.keep), child: const Text('Keep draft')),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;
    final ok = switch (choice) {
      _LeaveChoice.keep => await listing.saveDraft(),
      _LeaveChoice.discard => hasDraft ? await listing.discardDraft() : true,
    };
    if (ok && context.mounted) _leave(context);
  }
}

enum _LeaveChoice { keep, discard }

/// After publishing: list another item right away, or go back to My items.
class _PublishedView extends StatelessWidget {
  const _PublishedView();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final listing = context.watch<ListingController>();
    final title = listing.item?.title ?? 'Your item';
    final place = listing.placeLabel;

    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Icon(Icons.check_circle_outline, size: 56, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Semantics(
              header: true,
              liveRegion: true,
              child: Text('Your item is listed', style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
            ),
            const SizedBox(height: 8),
            Text(
              place.isEmpty
                  ? '$title is now visible to everyone moving into your building.'
                  : '$title is now visible to everyone moving into $place.',
              style: theme.textTheme.bodyLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              "We'll let you know when someone sends a request.",
              style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (listing.canAddAnother) ...[
                PrimaryButton(label: 'Add another item', onPressed: listing.startAnother),
                const SizedBox(height: 8),
              ],
              OutlinedButton(
                onPressed: () => ListingFlowScreen._leave(context),
                child: const Text('Done'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
