import 'package:intl/intl.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Dates and deadlines in Boston time and the user's local time (NFR-8).
///
/// Every `DateTime` the app stores is UTC. Move dates and times are chosen in
/// Boston time, because that is where the building is, whatever time zone the
/// user is in when they fill in the form.
abstract final class TimeFormatter {
  /// The time zone of the buildings. Move dates and deadlines are shown in it.
  static const String bostonZone = 'America/New_York';

  static bool _initialized = false;

  static tz.Location get _boston {
    if (!_initialized) {
      tzdata.initializeTimeZones();
      _initialized = true;
    }
    return tz.getLocation(bostonZone);
  }

  static tz.Location? _location(String zone) {
    _boston; // makes sure the time zone database is loaded
    try {
      return tz.getLocation(zone);
    } on tz.LocationNotFoundException {
      return null;
    }
  }

  /// [utc] as a wall-clock time in Boston.
  static tz.TZDateTime toBoston(DateTime utc) => tz.TZDateTime.from(utc, _boston);

  /// The UTC instant of a wall-clock time in Boston, for example 6:00 PM on Aug 31.
  static DateTime bostonToUtc(int year, int month, int day, [int hour = 0, int minute = 0]) =>
      tz.TZDateTime(_boston, year, month, day, hour, minute).toUtc();

  /// "Aug 31, 6:00 PM Boston (11:30 PM your time)". The local part is left out
  /// when [localZone] is Boston, empty, or unknown.
  static String formatDual(DateTime utc, String localZone) {
    final format = DateFormat('MMM d, h:mm a');
    final boston = '${format.format(toBoston(utc))} Boston';
    final local = localZone.isEmpty || localZone == bostonZone ? null : _location(localZone);
    if (local == null) return boston;
    final localTime = tz.TZDateTime.from(utc, local);
    if (localTime.timeZoneOffset == toBoston(utc).timeZoneOffset) return boston;
    final sameDay = DateFormat.yMd().format(localTime) == DateFormat.yMd().format(toBoston(utc));
    final localText = sameDay ? DateFormat('h:mm a').format(localTime) : format.format(localTime);
    return '$boston ($localText your time)';
  }

  /// "Aug 31" or "Aug 31, 6:00 PM" in Boston time.
  static String formatBostonDate(DateTime utc, {bool withTime = false}) =>
      DateFormat(withTime ? 'MMM d, h:mm a' : 'MMM d').format(toBoston(utc));

  /// Time left until [deadline]: "2 days left", "5 h 12 min left", "12 min left", or "Time's up".
  static String formatCountdown(DateTime deadline, DateTime now) {
    final left = deadline.difference(now);
    if (left <= Duration.zero) return "Time's up";
    if (left.inDays >= 2) return '${left.inDays} days left';
    if (left.inHours >= 1) return '${left.inHours} h ${left.inMinutes.remainder(60)} min left';
    return '${left.inMinutes < 1 ? 1 : left.inMinutes} min left';
  }

  /// Whole calendar days in Boston from [now] until [date]. 0 on the day itself, negative after it.
  static int bostonDaysBetween(DateTime now, DateTime date) {
    final a = toBoston(now);
    final b = toBoston(date);
    return DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
  }
}
