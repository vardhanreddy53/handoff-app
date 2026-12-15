/// Route paths. Use these instead of string literals in `context.go()`.
abstract final class Routes {
  /// The loading screen shown while the app checks if the user is signed in.
  static const String splash = '/';

  // Signed out
  /// Where the user types their Northeastern email to sign in (FR-1).
  static const String signIn = '/sign-in';
  /// Where the user types the 6-digit code from the email (FR-2).
  static const String enterCode = '/sign-in/code';
  /// Opens from the sign-in link in the email and finishes signing in (FR-1).
  static const String finishSignIn = '/sign-in/link';
  /// The help page. It opens signed in or not.
  static const String help = '/help';

  // Signed in, first time
  /// Shown once after the first sign-in, to add a name and phone (FR-38).
  static const String completeProfile = '/complete-profile';

  // Tabs
  /// The Home tab, with every handoff the user is part of (FR-3).
  static const String home = '/home';
  /// The Browse tab, where buyers look at items.
  static const String browse = '/browse';
  /// The My items tab, with the items the user is buying and selling.
  static const String myItems = '/my-items';
  /// The Profile tab: edit profile, History, help, and sign out (FR-4).
  static const String profile = '/profile';

  // Under Profile
  /// Where the user edits their name and phone (FR-4).
  static const String editProfile = '/profile/edit';
  /// Past handoffs with every item bought, sold, or expired (FR-39).
  static const String history = '/profile/history';

  /// Starting a handoff. Add `?role=moving-out` or `?role=moving-in` (the address flow).
  static const String newHandoff = '/handoff/new';

  /// One item a buyer is looking at, under the Browse tab (FR-14).
  /// [ownUnitId] is the unit the buyer is moving into, so the page can say "In your unit".
  static String browseItem(String itemId, {String? ownUnitId}) =>
      ownUnitId == null ? '$browse/item/$itemId' : '$browse/item/$itemId?unit=$ownUnitId';

  /// Adding an item (US-3). Use [newItemFor] or [finishDraft].
  static const String newItem = '/listing';

  /// A new item listed under the seller's moving-out handoff.
  static String newItemFor(String handoffId) => '$newItem?handoff=$handoffId';

  /// Finishing a saved draft.
  static String finishDraft(String itemId) => '$newItem?draft=$itemId';

  /// The seller's page for one item (FR-11), under the My items tab.
  static String manageItem(String itemId) => '$myItems/item/$itemId';

  /// The seller's Requests page for one item (FR-16 to FR-19).
  static String itemRequests(String itemId) => '${manageItem(itemId)}/requests';

  /// One deal after the seller accepts: confirm, pass, or cancel (FR-20, FR-42).
  static String deal(String dealId) => '$myItems/deal/$dealId';

  /// The buyer sends the advance (wireframe 08, FR-21).
  static String sendAdvance(String dealId) => '${deal(dealId)}/advance';

  /// The seller answers a change request or checks a sent advance (FR-21).
  static String confirmAdvance(String dealId) => '${deal(dealId)}/confirm';

  /// Every chat the user is in (FR-36). Opens over the tabs.
  static const String chats = '/chats';

  /// The seller's chats on one item.
  static String itemChats(String itemId) => '$chats?item=$itemId';

  /// One chat between a buyer and a seller about one item (FR-36).
  static String chat(String chatId) => '/chat/$chatId';

  /// The buyer's move-in check for one moving-in handoff (FR-26).
  static String moveInCheck(String buyerHandoffId) => '$myItems/move-in/$buyerHandoffId';

  /// Paying each seller after the check (FR-28).
  static String payBalance(String buyerHandoffId) => '${moveInCheck(buyerHandoffId)}/pay';

  /// The seller confirms one buyer's balance (FR-28).
  static String confirmBalance(String paymentId) => '$myItems/balance/$paymentId';

  /// My items, opened on Buying or Selling.
  static String myItemsTab({required bool selling}) => '$myItems?tab=${selling ? 'selling' : 'buying'}';

  /// Screens anyone can open, signed in or not.
  static const Set<String> public = {signIn, enterCode, finishSignIn, help};
}
