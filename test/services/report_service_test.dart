import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/models/report.dart';
import 'package:handoff/services/report_service.dart';
import 'package:mockito/mockito.dart';

import '../helpers.dart';
import '../mocks.dart';

void main() {
  late MockReportRepository repo;
  late ReportService service;

  setUp(() {
    repo = MockReportRepository();
    service = ReportService(reports: repo, clock: () => testNow);
  });

  /// Maya's listed bed frame (`i1`, sold by `u1`).
  Item listed() => testItem(published: true);

  test('files the report with what the reviewer needs, and hides the listing (FR-31)', () async {
    final report = await service.reportListing(
      listed(),
      reporterId: 'u2',
      reason: ReportReason.doesNotMatchPhotos,
      details: '  The photos show a different frame.  ',
    );

    verify(repo.submit(report)).called(1);
    expect(report.id, 'i1_u2');
    expect(report.sellerId, 'u1');
    expect(report.addressId, testAddressId);
    expect(report.itemTitle, listed().title);
    expect(report.details, 'The photos show a different frame.');
    expect(report.status, ReportStatus.pending);
    expect(report.createdAt, testNow);
  });

  test('blank details are saved as none', () async {
    final report =
        await service.reportListing(listed(), reporterId: 'u2', reason: ReportReason.spamOrDuplicate, details: '   ');
    expect(report.details, isNull);
  });

  test('refuses your own listing, an unlisted item, "Something else" without details, and long details', () async {
    Future<void> refused(Future<void> f, String message) =>
        expectLater(f, throwsA(isA<AppException>().having((e) => e.message, 'message', message)));

    await refused(
      service.reportListing(listed(), reporterId: 'u1', reason: ReportReason.spamOrDuplicate),
      "You can't report your own listing.",
    );
    await refused(
      service.reportListing(testItem(status: ItemStatus.sold), reporterId: 'u2', reason: ReportReason.spamOrDuplicate),
      'This listing is no longer up.',
    );
    await refused(
      service.reportListing(listed(), reporterId: 'u2', reason: ReportReason.other),
      "Tell us what's wrong with this listing.",
    );
    await refused(
      service.reportListing(listed(), reporterId: 'u2', reason: ReportReason.spamOrDuplicate, details: 'a' * 501),
      'Keep it under 500 characters.',
    );
    verifyNever(repo.submit(any));
  });

  test('passes on why the report could not be filed', () async {
    when(repo.submit(any)).thenThrow(const AppException('You already reported this listing.'));
    await expectLater(
      service.reportListing(listed(), reporterId: 'u2', reason: ReportReason.unsafeOrProhibited),
      throwsA(isA<AppException>().having((e) => e.message, 'message', 'You already reported this listing.')),
    );
  });
}
