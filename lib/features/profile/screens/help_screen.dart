import 'package:flutter/material.dart';

/// Who does a step of a handoff.
enum HelpRole {
  /// A step for every student.
  everyone('Everyone'),
  /// A step for the student moving out, who sells.
  movingOut('Moving out'),
  /// A step for the student moving in, who buys.
  movingIn('Moving in');

  const HelpRole(this.label);

  /// The words shown on the step, such as "Moving out".
  final String label;
}

/// One step of a handoff on the help page: who does it, a one-line summary,
/// and the details shown when the step is opened.
class HelpStep {
  /// Creates a step with its [title], [role], [summary], and [details].
  const HelpStep(this.title, this.role, this.summary, this.details);

  /// The name of the step, such as "Sign in".
  final String title;
  /// Who does this step.
  final HelpRole role;
  /// One line that says what happens in this step.
  final String summary;
  /// The sentences shown when the step is opened.
  final List<String> details;
}

/// A topic that is not a step, such as what happens when a deal falls through.
class HelpTopic {
  /// Creates a topic with its [title], [icon], and [details].
  const HelpTopic(this.title, this.icon, this.details);

  /// The name of the topic, such as "Staying safe".
  final String title;
  /// The icon shown next to the title.
  final IconData icon;
  /// The sentences shown when the topic is opened.
  final List<String> details;
}

/// "How Handoff works" (FR-34): each step of a handoff, in order, in short
/// plain sentences (NFR-7). The button names match the app's labels, so a
/// student can find them. Opens from Sign in, Home, and Profile, so it works
/// signed out too.
///
/// Push alerts (FR-30) are Backlog, so nothing here says the app will tell you.
class HelpScreen extends StatelessWidget {
  /// Creates the help screen.
  const HelpScreen({super.key});

  /// The stages from the guide's "Journey at a glance".
  static const List<HelpStep> steps = [
    HelpStep('Sign in', HelpRole.everyone, 'Use your Northeastern email. There is no password.', [
      'Enter your @northeastern.edu email. We email you a sign-in link.',
      'The email also has a 6-digit code. Type it in if you opened the email on another device.',
      'The link and the code work for 15 minutes.',
      'The first time, add the name other students will see. A phone number is optional and stays hidden.',
    ]),
    HelpStep('Add your address', HelpRole.everyone, 'Add your street address, unit, and move date.', [
      'On Home, tap "I\'m moving out" or "I\'m moving in".',
      'Everyone with the same street address sees the same items, whatever their unit.',
      'You can have one move-out and one move-in at a time. Moving out and moving in at once? Add both.',
      'Added the wrong place? Delete that move on Home, then add the right one.',
    ]),
    HelpStep('List your items', HelpRole.movingOut, 'Take photos, check what the app fills in, and set a price.', [
      'In My items, open Selling and tap "Add item". Add up to 5 photos.',
      'The app suggests a title, category, and description. Fields it filled in are yellow. '
          'Tap "Looks right" or edit each one.',
      'You set the price. Turn on "Free" to give the item away.',
      'Tap "Publish item". Everyone at your address can now see it.',
    ]),
    HelpStep('Browse your building', HelpRole.movingIn, 'See every item listed at your address.', [
      'Search by keyword, filter by unit, and sort by price, date listed, move-out date, or unit.',
      '"Your unit" means the item stays where it is. Other items need to be carried from their unit.',
      'Switch to Map to see the building and how far it is from campus, and to get directions.',
    ]),
    HelpStep('Ask questions', HelpRole.everyone, 'Optional: chat about an item or ask for more photos.', [
      'Each item has its own chat for each buyer.',
      'Your phone and email stay hidden. Tap "Share my number" when you\'re ready.',
      'Chats are deleted 10 to 15 days after the later move date. The date is shown at the top of the chat.',
      'Buyers can tap "Ask for more photos". The seller sees the ask on the item\'s page.',
    ]),
    HelpStep('Send a request', HelpRole.movingIn, 'Buy at the listed price, or tap "Offer a price".', [
      'For a free item, tap "Ask for it".',
      'The seller sees your name and the unit you\'re moving into. Not your phone or email.',
      'Requests have no timer. They stay open until the item is sold, the listing expires, or you withdraw.',
      'If the seller counters with a different price, you can accept it, offer again, or withdraw.',
    ]),
    HelpStep('Choose a buyer', HelpRole.movingOut, 'Compare the requests and accept one when you\'re ready.', [
      'There is no rush. You can wait for more requests.',
      'You can counter a request with a different price.',
      'When you accept, you set the advance: from \$0 up to the full price.',
      'The item is then hidden from everyone else. The other requests wait in line in case the deal falls through.',
    ]),
    HelpStep('Send the advance', HelpRole.movingIn, 'Pay the advance and tap "I\'ve sent", or pass.', [
      'You have 24 hours after the seller accepts, or until the seller\'s move-out if that comes first.',
      'Pay the seller outside the app with Venmo, Zelle, or cash. Pick how you paid, then tap "I\'ve sent".',
      'If the advance is \$0, just confirm. The item is yours right away.',
      'Want a different advance? Tap "Ask to change". The seller can update it.',
      'Changed your mind? Tap "Pass on this item". There is no penalty.',
    ]),
    HelpStep('Mark it sold', HelpRole.movingOut, 'Check your payment app, then say if the advance arrived.', [
      'Tap "Yes, I got it". The item is sold and shows on both lists in My items.',
      'If it didn\'t arrive, tap "Not received". The buyer can check and send it again.',
      'Handoff doesn\'t hold, check, or refund advances. Sort out any problem with the other student.',
    ]),
    HelpStep('Do the move-in check', HelpRole.movingIn, 'On move-in day, check each item against the photos.', [
      'In My items, open Buying and tap "Start move-in check".',
      'For each item, mark "Here" and "Matches photos". You can add your own photo.',
      'A missing item comes off what you owe that seller.',
      'If an item doesn\'t match, add a note. The balance stays the same. Agree on any change with the seller.',
      'You can\'t change your answers after you confirm.',
    ]),
    HelpStep('Pay and close', HelpRole.everyone, 'Pay each seller the balance. The seller confirms it.', [
      'The balance is the price minus the advance and any missing items.',
      'Pay outside the app. Pick Venmo, Zelle, or cash, then tap "I\'ve paid".',
      'The seller confirms they got it. When every seller has confirmed, your handoff is complete.',
      'See past handoffs in Profile, under History.',
    ]),
  ];

  /// Other topics, shown after the steps.
  static const List<HelpTopic> topics = [
    HelpTopic('If a deal falls through', Icons.replay, [
      'If the buyer passes or runs out of time, the item is listed again. '
          'The requests in line open again, and the seller can accept another one.',
      'Either of you can cancel a deal before the handoff is complete. '
          'The item is listed again unless the seller has moved out.',
      'Money already paid is settled between the two of you.',
    ]),
    HelpTopic('When listings end', Icons.event_busy_outlined, [
      'Listings end at the seller\'s move-out. Unsold items disappear from Browse.',
      'My items shows a warning when unsold items are about to expire.',
      'Sold items stay on both lists until the handoff is complete.',
    ]),
    HelpTopic('Staying safe', Icons.shield_outlined, [
      'Everyone signs in with a Northeastern email.',
      'Your phone and email stay hidden until you share them in a chat.',
      'See a problem with a listing? Tap the flag on its page to report it. '
          'It\'s hidden while we review it, and the seller won\'t see who reported it.',
    ]),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('How Handoff works')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
              child: Text(
                'Handoff passes your things to the student moving in after you. '
                'Here is each step, in order. Tap a step to see more.',
                style: theme.textTheme.bodyLarge,
              ),
            ),
            for (final (index, step) in steps.indexed)
              _HelpCard(
                leading: CircleAvatar(
                  radius: 18,
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: theme.colorScheme.onPrimary,
                  child: Text('${index + 1}', semanticsLabel: 'Step ${index + 1}'),
                ),
                title: step.title,
                role: step.role,
                summary: step.summary,
                details: step.details,
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
              child: Text('Good to know', style: theme.textTheme.titleMedium),
            ),
            for (final topic in topics)
              _HelpCard(
                leading: Icon(topic.icon, color: theme.colorScheme.primary),
                title: topic.title,
                details: topic.details,
              ),
            const SizedBox(height: 8),
            Card(
              color: theme.colorScheme.tertiaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Handoff never takes, holds, or refunds money. '
                  'You pay the other student directly with Venmo, Zelle, or cash.',
                  style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onTertiaryContainer),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A card that opens to show its details as a bulleted list.
class _HelpCard extends StatelessWidget {
  const _HelpCard({required this.leading, required this.title, required this.details, this.role, this.summary});

  final Widget leading;
  final String title;
  final HelpRole? role;
  final String? summary;
  final List<String> details;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        leading: leading,
        title: Text(title, style: theme.textTheme.titleMedium),
        subtitle: role == null && summary == null
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (role != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        role!.label,
                        style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary),
                      ),
                    ),
                  if (summary != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(summary!, style: muted),
                    ),
                ],
              ),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          for (final line in details)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(child: Text('•', style: theme.textTheme.bodyLarge)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(line, style: theme.textTheme.bodyLarge)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
