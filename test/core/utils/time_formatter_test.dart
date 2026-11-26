import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/utils/time_formatter.dart';

void main() {
  group('TimeFormatter', () {
    test('bostonToUtc handles summer (EDT) and winter (EST)', () {
      expect(TimeFormatter.bostonToUtc(2026, 8, 31, 18), DateTime.utc(2026, 8, 31, 22));
      expect(TimeFormatter.bostonToUtc(2026, 1, 10, 12), DateTime.utc(2026, 1, 10, 17));
    });

    test('toBoston converts back to the wall-clock time', () {
      final boston = TimeFormatter.toBoston(DateTime.utc(2026, 8, 31, 22));
      expect([boston.month, boston.day, boston.hour], [8, 31, 18]);
    });

    test('formatDual shows Boston and local time, like wireframe 08', () {
      final deadline = DateTime.utc(2026, 8, 30, 18, 14);
      expect(TimeFormatter.formatDual(deadline, 'Asia/Kolkata'), 'Aug 30, 2:14 PM Boston (11:44 PM your time)');
    });

    test('formatDual adds the date when the local day differs', () {
      final deadline = DateTime.utc(2026, 8, 31, 1);
      expect(TimeFormatter.formatDual(deadline, 'Asia/Kolkata'), 'Aug 30, 9:00 PM Boston (Aug 31, 6:30 AM your time)');
    });

    test('formatDual leaves out the local part for Boston, empty, or unknown zones', () {
      final deadline = DateTime.utc(2026, 8, 30, 18, 14);
      for (final zone in ['America/New_York', '', 'Not/AZone', 'America/Toronto']) {
        expect(TimeFormatter.formatDual(deadline, zone), 'Aug 30, 2:14 PM Boston', reason: zone);
      }
    });

    test('formatCountdown', () {
      final now = DateTime.utc(2026, 8, 20, 12);
      expect(TimeFormatter.formatCountdown(now.add(const Duration(days: 3, hours: 2)), now), '3 days left');
      expect(TimeFormatter.formatCountdown(now.add(const Duration(hours: 5, minutes: 12)), now), '5 h 12 min left');
      expect(TimeFormatter.formatCountdown(now.add(const Duration(minutes: 12)), now), '12 min left');
      expect(TimeFormatter.formatCountdown(now.add(const Duration(seconds: 20)), now), '1 min left');
      expect(TimeFormatter.formatCountdown(now, now), "Time's up");
    });

    test('bostonDaysBetween counts Boston calendar days, even late at night', () {
      final moveOut = DateTime.utc(2026, 8, 31, 22); // Aug 31, 6 PM Boston
      expect(TimeFormatter.bostonDaysBetween(DateTime.utc(2026, 8, 20, 14), moveOut), 11);
      // Aug 21, 2 AM UTC is still Aug 20 in Boston.
      expect(TimeFormatter.bostonDaysBetween(DateTime.utc(2026, 8, 21, 2), moveOut), 11);
      expect(TimeFormatter.bostonDaysBetween(DateTime.utc(2026, 8, 31, 13), moveOut), 0);
      expect(TimeFormatter.bostonDaysBetween(DateTime.utc(2026, 9, 2, 13), moveOut), -2);
    });
  });
}
