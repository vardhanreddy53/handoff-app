import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/data/models/report.dart';

import '../../helpers.dart';

Report _report() => Report(
      id: Report.idFor('i1', 'u2'),
      itemId: 'i1',
      sellerId: 'u1',
      addressId: testAddressId,
      itemTitle: 'Full-size bed frame',
      reporterId: 'u2',
      reason: ReportReason.spamOrDuplicate,
      details: 'Listed twice.',
      createdAt: testNow,
    );

void main() {
  test('one report per person per listing', () {
    expect(Report.idFor('i1', 'u2'), 'i1_u2');
  });

  test('reasons read as plain words (NFR-7)', () {
    expect(ReportReason.values.map((r) => r.label), [
      "It doesn't match the photos",
      "It's unsafe or not allowed",
      "It's spam or a duplicate",
      'Something else',
    ]);
  });

  test('starts pending; a review records the outcome, note, and time', () {
    final report = _report();
    expect(report.isPending, isTrue);
    report.resolve(ReportStatus.dismissed, 'Photos match.', testNow);
    expect(report.status, ReportStatus.dismissed);
    expect(report.reviewerNote, 'Photos match.');
    expect(report.reviewedAt, testNow);
    expect(() => report.resolve(ReportStatus.pending, null, testNow), throwsArgumentError);
  });

  test('round-trips through a map; unknown values fall back safely', () {
    final report = _report();
    expect(Report.fromMap(report.id, report.toMap()).toMap(), report.toMap());
    final odd = Report.fromMap('x', {'reason': 'nonsense', 'status': 'nonsense'});
    expect(odd.reason, ReportReason.other);
    expect(odd.status, ReportStatus.pending);
  });
}
