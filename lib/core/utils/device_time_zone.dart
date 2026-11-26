import 'package:flutter_timezone/flutter_timezone.dart';

/// The phone's time zone as an IANA name, like "America/New_York" or "Asia/Kolkata".
///
/// TimeFormatter.formatDual needs this form to show "your time" next to Boston
/// time (NFR-8). Abbreviations like "EST" or "IST" are ambiguous and won't work.
/// Returns an empty string if the phone doesn't report one.
Future<String> deviceTimeZone() async {
  try {
    return (await FlutterTimezone.getLocalTimezone()).identifier;
  } catch (_) {
    return '';
  }
}
