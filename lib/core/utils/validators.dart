import '../constants/app_constants.dart';

/// Form validators. Each returns null when the value is fine, or a short message to show.
abstract final class Validators {
  static final RegExp _localPart = RegExp(r"^[a-z0-9.!#$%&'*+/=?^_`{|}~-]+$");
  static final RegExp _digitsOnly = RegExp(r'^\d+$');

  /// Trims and lower-cases an email so "Arjun.R@Northeastern.edu " and
  /// "arjun.r@northeastern.edu" are the same account.
  static String normalizeEmail(String email) => email.trim().toLowerCase();

  /// True only for a well-formed address ending in @northeastern.edu (US-1).
  static bool isNortheasternEmail(String email) {
    final normalized = normalizeEmail(email);
    final at = normalized.lastIndexOf('@');
    if (at <= 0) return false;
    final local = normalized.substring(0, at);
    final domain = normalized.substring(at + 1);
    return domain == AppConstants.allowedEmailDomain && _localPart.hasMatch(local);
  }

  /// Checks a full email field. It must be a @northeastern.edu address (US-1).
  static String? northeasternEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Enter your Northeastern email.';
    if (!isNortheasternEmail(email)) {
      return 'Use your @${AppConstants.allowedEmailDomain} email.';
    }
    return null;
  }

  /// The fixed end of every email, shown after the username field.
  static const String emailSuffix = '@${AppConstants.allowedEmailDomain}';
  static final RegExp _username = RegExp(r'^[a-z0-9._+-]+$');

  /// The part of a Northeastern email before "@northeastern.edu". Sign-in asks only
  /// for this and adds the domain itself, so no other domain can be entered (US-1).
  static String usernameFromEmail(String email) {
    final trimmed = email.trim();
    return trimmed.toLowerCase().endsWith(emailSuffix)
        ? trimmed.substring(0, trimmed.length - emailSuffix.length)
        : trimmed;
  }

  /// The full, normalized Northeastern email for [username].
  static String emailFromUsername(String username) => normalizeEmail('${usernameFromEmail(username)}$emailSuffix');

  /// Checks the username field on sign-in: only the part before [emailSuffix], with no "@".
  static String? northeasternUsername(String? value) {
    final username = normalizeEmail(value ?? '');
    if (username.isEmpty) return 'Enter your Northeastern username.';
    if (username.contains('@')) return 'Type only the part before $emailSuffix.';
    if (!_username.hasMatch(username) ||
        username.startsWith('.') ||
        username.endsWith('.') ||
        username.contains('..')) {
      return 'Use only letters, numbers, dots, hyphens, or underscores.';
    }
    return null;
  }

  /// Checks the name other students see. It can't be empty or too long.
  static String? displayName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Enter the name other students will see.';
    if (name.length > AppConstants.maxDisplayNameLength) {
      return 'Use ${AppConstants.maxDisplayNameLength} characters or fewer.';
    }
    return null;
  }

  /// Phone is optional. If given, it must have 10 to 15 digits.
  static String? optionalPhone(String? value) {
    final phone = value?.trim() ?? '';
    if (phone.isEmpty) return null;
    final digits = phone.replaceAll(RegExp(r'[\s().+-]'), '');
    if (!_digitsOnly.hasMatch(digits) || digits.length < 10 || digits.length > 15) {
      return 'Enter a phone number with 10 to 15 digits, or leave it blank.';
    }
    return null;
  }

  /// Checks the sign-in code from the email. It must be exactly 6 digits.
  static String? signInCode(String? value) {
    final code = value?.trim() ?? '';
    if (code.length != AppConstants.signInCodeLength || !_digitsOnly.hasMatch(code)) {
      return 'Enter the ${AppConstants.signInCodeLength}-digit code from the email.';
    }
    return null;
  }
}
