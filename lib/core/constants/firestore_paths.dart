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

  static const String addresses = 'addresses';

  /// Subcollection `addresses/{id}/members/{userId}`: everyone who joined the address.
  /// Security rules use it to show units and items only to them (NFR-3).
  static const String members = 'members';
  static const String units = 'units';
  static const String handoffs = 'handoffs';
  static const String items = 'items';
  static const String photoRequests = 'photoRequests';
  static const String requests = 'requests';
  static const String deals = 'deals';
  static const String cancellations = 'cancellations';
  static const String moveInChecks = 'moveInChecks';
  static const String balancePayments = 'balancePayments';
  static const String chats = 'chats';
  static const String messages = 'messages';
  static const String reports = 'reports';
  static const String notifications = 'notifications';
}
