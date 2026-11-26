/// App-wide rules from the SRS, in one place so they are easy to find and change.
abstract final class AppConstants {
  /// Only this email domain can sign in (US-1). NFR-14 (Backlog) will move this to config.
  static const String allowedEmailDomain = 'northeastern.edu';

  /// The 6-digit code in the sign-in email is valid for this long (US-1).
  static const Duration signInLinkLifetime = Duration(minutes: 15);

  /// How long the user waits before asking for another sign-in email (wireframe 10).
  static const Duration resendCooldown = Duration(seconds: 45);

  /// Number of digits in the sign-in code (FR-2).
  static const int signInCodeLength = 6;

  /// Buyers confirm an accepted request within this window, or by the seller's move-out (FR-20).
  static const Duration confirmationWindow = Duration(hours: 24);

  /// Sellers are reminded this long before their move-out date (FR-25).
  static const Duration expiryReminderLead = Duration(days: 3);

  /// Most photos a seller can add to one item (FR-8).
  static const int maxPhotosPerItem = 5;

  /// Longest display name we accept.
  static const int maxDisplayNameLength = 40;

  /// Smallest touch target on Android, in dp (NFR-6). iOS needs 44 pt, so 48 covers both.
  static const double minTouchTarget = 48;
}
