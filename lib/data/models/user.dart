// Model: User, NotificationPreferences, PublicProfile (FR-4, FR-38).
// Note: firebase_auth also defines `User`. Import it with a prefix where both are needed.

import '../../core/utils/validators.dart';
import 'browse_sort.dart';
import 'request_sort.dart';

/// Which push alerts the user wants (FR-30). Stored inside the User document.
///
/// Push alerts are Backlog, so nothing in the app shows or changes these yet.
/// They stay in the User document so the choices are ready when alerts are built.
class NotificationPreferences {
  /// Creates preferences. Everything is on by default.
  const NotificationPreferences({
    this.pushEnabled = true,
    this.requestsAndOffers = true,
    this.dealUpdates = true,
    this.messages = true,
    this.reminders = true,
  });

  /// Master switch. When off, no push alerts are sent, whatever the other settings say.
  final bool pushEnabled;
  /// Alerts about requests and offers.
  final bool requestsAndOffers;
  /// Alerts about changes to a deal.
  final bool dealUpdates;
  /// Alerts about new chat messages.
  final bool messages;
  /// Reminders, for example before a deadline.
  final bool reminders;

  /// A copy with the master switch turned on or off.
  NotificationPreferences setPushEnabled(bool enabled) => copyWith(pushEnabled: enabled);

  /// A copy with the given settings changed.
  NotificationPreferences copyWith({
    bool? pushEnabled,
    bool? requestsAndOffers,
    bool? dealUpdates,
    bool? messages,
    bool? reminders,
  }) {
    return NotificationPreferences(
      pushEnabled: pushEnabled ?? this.pushEnabled,
      requestsAndOffers: requestsAndOffers ?? this.requestsAndOffers,
      dealUpdates: dealUpdates ?? this.dealUpdates,
      messages: messages ?? this.messages,
      reminders: reminders ?? this.reminders,
    );
  }

  /// The map stored for these preferences inside the User document.
  Map<String, dynamic> toMap() => {
        'pushEnabled': pushEnabled,
        'requestsAndOffers': requestsAndOffers,
        'dealUpdates': dealUpdates,
        'messages': messages,
        'reminders': reminders,
      };

  /// Reads stored preferences. Missing ones default to on.
  factory NotificationPreferences.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const NotificationPreferences();
    return NotificationPreferences(
      pushEnabled: map['pushEnabled'] as bool? ?? true,
      requestsAndOffers: map['requestsAndOffers'] as bool? ?? true,
      dealUpdates: map['dealUpdates'] as bool? ?? true,
      messages: map['messages'] as bool? ?? true,
      reminders: map['reminders'] as bool? ?? true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NotificationPreferences &&
      other.pushEnabled == pushEnabled &&
      other.requestsAndOffers == requestsAndOffers &&
      other.dealUpdates == dealUpdates &&
      other.messages == messages &&
      other.reminders == reminders;

  @override
  int get hashCode => Object.hash(pushEnabled, requestsAndOffers, dealUpdates, messages, reminders);
}

/// A signed-in student. Stored in `users/{id}`, which only the owner can read,
/// because it holds the email and phone (NFR-3). What other students see is [PublicProfile].
class User {
  /// Creates a user record.
  User({
    required this.id,
    required this.email,
    required this.createdAt,
    required this.lastActiveAt,
    this.name = '',
    this.emailVerified = false,
    this.profileComplete = false,
    this.photoUrl,
    this._phone,
    this.timeZone = '',
    this.notificationPrefs = const NotificationPreferences(),
    this.savedBrowseSort,
    this.savedRequestSort,
    List<String> deviceTokens = const [],
  }) : deviceTokens = List.of(deviceTokens);

  /// The Firebase Auth user id, also the document id.
  final String id;
  /// The Northeastern email the user signed in with.
  final String email;
  /// When the User document was created.
  final DateTime createdAt;
  /// The full name, shown to other students.
  String name;
  /// Whether the Northeastern email is verified.
  bool emailVerified;
  /// True once the first sign-in setup is done (FR-38).
  bool profileComplete;
  /// The profile photo, or null for none.
  String? photoUrl;
  String? _phone;
  /// The phone's time zone, for example "America/Chicago". Times are shown
  /// in this zone next to Boston time. Empty if unknown.
  String timeZone;
  /// Which push alerts the user wants.
  NotificationPreferences notificationPrefs;

  /// The Browse sort the user asked to remember, or null for the default (FR-17).
  BrowseSort? savedBrowseSort;

  /// The Requests sort the seller asked to remember, or null for the default (FR-17).
  RequestSort? savedRequestSort;

  /// Firebase Cloud Messaging device tokens for push alerts. Unrelated to the advance.
  final List<String> deviceTokens;
  /// When the user was last active.
  DateTime lastActiveAt;

  /// Hidden from other users until the owner taps "Share my number" in a chat (FR-36).
  String? get phone => _phone;

  /// The first word of [name].
  String get firstName => name.trim().split(RegExp(r'\s+')).first;

  /// True only for a well-formed @northeastern.edu address.
  static bool isNortheasternEmail(String email) => Validators.isNortheasternEmail(email);

  /// First sign-in setup (FR-38).
  void completeProfile(String name, String? photoUrl, String? phone) {
    updateProfile(name, photoUrl, phone);
    profileComplete = true;
  }

  /// Edit from Profile (FR-4). Blank phone or photo means none.
  void updateProfile(String name, String? photoUrl, String? phone) {
    this.name = name.trim();
    this.photoUrl = _blankToNull(photoUrl);
    _phone = _blankToNull(phone);
  }

  /// Adds a device for push alerts, if it isn't there yet.
  void addDeviceToken(String token) {
    if (!deviceTokens.contains(token)) deviceTokens.add(token);
  }

  /// Removes a device from push alerts.
  void removeDeviceToken(String token) => deviceTokens.remove(token);

  /// The part other students can see.
  PublicProfile toPublicProfile() => PublicProfile(id: id, name: name, photoUrl: photoUrl, verified: emailVerified);

  /// The Firestore fields for this user.
  Map<String, dynamic> toMap() => {
        'name': name,
        'email': email,
        'emailVerified': emailVerified,
        'profileComplete': profileComplete,
        'photoUrl': photoUrl,
        'phone': _phone,
        'timeZone': timeZone,
        'notificationPrefs': notificationPrefs.toMap(),
        'savedBrowseSort': savedBrowseSort?.toMap(),
        'savedRequestSort': savedRequestSort?.toMap(),
        'deviceTokens': deviceTokens,
        'createdAt': createdAt,
        'lastActiveAt': lastActiveAt,
      };

  /// Reads a user stored under [id].
  factory User.fromMap(String id, Map<String, dynamic> map) {
    final createdAt = map['createdAt'] as DateTime? ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    return User(
      id: id,
      email: map['email'] as String? ?? '',
      name: map['name'] as String? ?? '',
      emailVerified: map['emailVerified'] as bool? ?? false,
      profileComplete: map['profileComplete'] as bool? ?? false,
      photoUrl: map['photoUrl'] as String?,
      phone: map['phone'] as String?,
      timeZone: map['timeZone'] as String? ?? '',
      notificationPrefs: NotificationPreferences.fromMap(map['notificationPrefs'] as Map<String, dynamic>?),
      savedBrowseSort: BrowseSort.fromMap(map['savedBrowseSort']),
      savedRequestSort: RequestSort.fromMap(map['savedRequestSort']),
      deviceTokens: (map['deviceTokens'] as List?)?.whereType<String>().toList() ?? const [],
      createdAt: createdAt,
      lastActiveAt: map['lastActiveAt'] as DateTime? ?? createdAt,
    );
  }

  static String? _blankToNull(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }
}

/// The part of a user other students can see: name, photo, and whether the
/// Northeastern email is verified. Stored in `publicProfiles/{id}`.
class PublicProfile {
  /// Creates a public profile.
  const PublicProfile({required this.id, required this.name, this.photoUrl, this.verified = false});

  /// The id of the user it belongs to.
  final String id;
  /// The user's full name.
  final String name;
  /// The profile photo, or null for none.
  final String? photoUrl;
  /// Whether the Northeastern email is verified.
  final bool verified;

  /// The Firestore fields for this profile.
  Map<String, dynamic> toMap() => {'name': name, 'photoUrl': photoUrl, 'verified': verified};

  /// Reads the profile stored under [id].
  factory PublicProfile.fromMap(String id, Map<String, dynamic> map) => PublicProfile(
        id: id,
        name: map['name'] as String? ?? '',
        photoUrl: map['photoUrl'] as String?,
        verified: map['verified'] as bool? ?? false,
      );
}
