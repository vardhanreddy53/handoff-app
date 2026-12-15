/// Firestore collection names. Use these instead of string literals so a typo
/// can't send data to the wrong collection.
abstract final class FirestorePaths {
  /// Private account data (email, phone, alert settings). Readable by the owner only (NFR-3).
  static const String users = 'users';

  /// What other students see about a user: name and photo only.
  static const String publicProfiles = 'publicProfiles';

  /// Sign-in codes, written and read only by Cloud Functions (FR-2).
  static const String signInCodes = 'signInCodes';

  /// Outgoing email, read by the Trigger Email extension.
  static const String mail = 'mail';

  /// Apartment buildings, one document per address (FR-5).
  static const String addresses = 'addresses';

  /// Subcollection `addresses/{id}/members/{userId}`: everyone who joined the address.
  /// Security rules use it to show units and items only to them (NFR-3).
  static const String members = 'members';
  /// Apartments inside an address. Roommates share one unit (FR-6).
  static const String units = 'units';
  /// One user moving out of or into one unit (FR-3).
  static const String handoffs = 'handoffs';
  /// Items that sellers are leaving behind, drafts included (FR-8 to FR-11).
  static const String items = 'items';
  /// Buyers asking a seller for more photos of an item (FR-12).
  static const String photoRequests = 'photoRequests';
  /// Buyers' requests and offers on items (FR-15).
  static const String requests = 'requests';
  /// Accepted requests, from acceptance to completion (FR-18 to FR-21).
  static const String deals = 'deals';
  /// Records of cancelled deals (FR-42).
  static const String cancellations = 'cancellations';
  /// The buyer's move-in check, one per moving-in handoff (FR-26).
  static const String moveInChecks = 'moveInChecks';
  /// The balance one buyer owes one seller after the move-in check (FR-28).
  static const String balancePayments = 'balancePayments';
  /// Temporary chats between a buyer and a seller about one item (FR-36).
  static const String chats = 'chats';
  /// Subcollection `chats/{chatId}/messages/{id}`: the messages in one chat.
  static const String messages = 'messages';
  /// Students' reports of listings (FR-31).
  static const String reports = 'reports';
  /// Alerts written by Cloud Functions (FR-30).
  static const String notifications = 'notifications';
}
