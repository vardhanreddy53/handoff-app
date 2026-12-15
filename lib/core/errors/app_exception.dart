/// What kind of failure happened, so the UI can decide whether to offer a retry (NFR-10).
enum AppErrorKind { network, auth, permission, notFound, validation, unknown }

/// The one error type that screens and controllers handle.
///
/// [message] is shown to the user as is, so it must be a short, plain sentence (NFR-7).
class AppException implements Exception {
  /// Creates an error with the text to show and, if known, its kind and cause.
  const AppException(this.message, {this.kind = AppErrorKind.unknown, this.cause});

  /// The text shown to the user.
  final String message;
  /// What kind of failure it was. It decides [canRetry].
  final AppErrorKind kind;

  /// The original error, kept for logs. Never shown to the user.
  final Object? cause;

  /// Network and unknown failures may work on a second try. Others need the user to change something.
  bool get canRetry => kind == AppErrorKind.network || kind == AppErrorKind.unknown;

  /// Used when nothing more useful can be said about the failure.
  static const AppException generic = AppException('Something went wrong. Please try again.');

  @override
  String toString() => 'AppException(${kind.name}): $message';
}
