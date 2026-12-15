import 'package:flutter_test/flutter_test.dart';

/// Checks the screen that [tester] shows against Flutter's accessibility
/// guidelines (NFR-6):
///
/// - every tap target is at least 48 × 48 dp on Android and 44 × 44 pt on iOS,
/// - everything a screen reader can tap has a label for TalkBack and VoiceOver,
/// - text contrast meets WCAG 2.1 AA (4.5:1 for normal text, 3:1 for large text).
///
/// Call it after the screen is pumped, in each theme the test covers.
Future<void> expectMeetsAccessibilityGuidelines(WidgetTester tester) async {
  final semantics = tester.ensureSemantics();
  await tester.pump();
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
  semantics.dispose();
}
