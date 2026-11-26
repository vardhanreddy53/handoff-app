/// Route paths. Use these instead of string literals in `context.go()`.
abstract final class Routes {
  static const String splash = '/';

  // Signed out
  static const String signIn = '/sign-in';
  static const String enterCode = '/sign-in/code';
  static const String finishSignIn = '/sign-in/link';
  static const String help = '/help';

  // Signed in, first time
  static const String completeProfile = '/complete-profile';

  // Tabs
  static const String home = '/home';
  static const String browse = '/browse';
  static const String myItems = '/my-items';
  static const String alerts = '/alerts';
  static const String profile = '/profile';

  // Under Profile
  static const String editProfile = '/profile/edit';
  static const String alertSettings = '/profile/alerts';
  static const String history = '/profile/history';

  /// Starting a handoff. Add `?role=moving-out` or `?role=moving-in` (the address flow).
  static const String newHandoff = '/handoff/new';

  /// Screens anyone can open, signed in or not.
  static const Set<String> public = {signIn, enterCode, finishSignIn, help};
}
