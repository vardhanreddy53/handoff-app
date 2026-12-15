import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/theme/app_theme.dart';
import 'package:handoff/data/models/user.dart';
import 'package:handoff/features/auth/controllers/auth_controller.dart';
import 'package:handoff/features/browse/controllers/browse_controller.dart';
import 'package:handoff/features/browse/controllers/item_detail_controller.dart';
import 'package:handoff/features/browse/screens/browse_screen.dart';
import 'package:handoff/features/browse/screens/item_detail_screen.dart';
import 'package:handoff/features/requests/controllers/buyer_request_controller.dart';
import 'package:handoff/features/browse/screens/sort_sheet.dart';
import 'package:handoff/data/models/browse_sort.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';

import '../../helpers.dart';
import '../../mocks.dart';
import 'browse_test_data.dart';
import '../../accessibility.dart';

/// Browse, the sort sheet, and Item detail render in light and dark themes, at
/// normal and 200% text, on a small phone, without layout errors (NFR-6).
void main() {
  final screens = <String, Widget Function()>{
    'Browse': () => const BrowseScreen(),
    'Item detail': () => const ItemDetailScreen(ownUnitId: 'addr_2'),
    'Report sheet': () => const Scaffold(body: ReportSheet()),
    'Sort sheet': () => Scaffold(
          body: SortSheet<BrowseSortField>(
            options: browseSortOptions,
            field: BrowseSortField.price,
            order: SortOrder.ascending,
            remember: true,
          ),
        ),
  };

  for (final MapEntry(key: name, value: build) in screens.entries) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('$name renders and meets accessibility guidelines (${dark ? 'dark' : 'light'}, ${scale}x text)', (tester) async {
          tester.view.physicalSize = const Size(360 * 3, 690 * 3);
          tester.view.devicePixelRatio = 3;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

          final browse = MockBrowseService();
          when(browse.now()).thenReturn(DateTime.utc(2026, 8, 25));
          when(browse.watchMovingIn(any)).thenAnswer((_) => Stream.value([buyerHandoff()]));
          when(browse.watchAvailable(any)).thenAnswer((_) => Stream.value([
                listed('bed', title: 'Full-size bed frame with headboard', priceCents: 4000),
                listed('lamp', title: 'Desk lamp', free: true, unitId: 'addr_basement', unitLabel: 'Unit BASEMENT'),
                listed('ac', title: 'Window AC unit', priceCents: 6000, unitId: 'addr_10', unitLabel: 'Unit 10'),
              ]));
          when(browse.watchItem(any)).thenAnswer((_) => Stream.value(listed('bed',
              title: 'Full-size bed frame with headboard',
              priceCents: 4000,
              description: 'Metal frame with slats, no squeaks. Stays assembled in the bedroom.')));
          when(browse.seller(any))
              .thenAnswer((_) async => const PublicProfile(id: 'seller', name: 'Maya Chandrasekaran', verified: true));

          final authService = MockAuthService();
          final users = StreamController<User?>();
          when(authService.authChanges()).thenAnswer((_) => users.stream);
          final auth = AuthController(authService);
          addTearDown(auth.dispose);
          addTearDown(users.close);
          users.add(testUser(id: buyerId)..timeZone = 'Asia/Kolkata');

          await tester.pumpWidget(
            MultiProvider(
              providers: [
                ChangeNotifierProvider.value(value: auth),
                ChangeNotifierProvider(
                  create: (_) => BrowseController(browse, MockProfileService(), userId: buyerId),
                ),
                ChangeNotifierProvider(
                  create: (_) => ItemDetailController(browse, MockListingService(), MockReportService(), itemId: 'bed', userId: buyerId),
                ),
                ChangeNotifierProvider(
                  create: (_) => BuyerRequestController(
                    MockRequestService(),
                    itemId: 'bed',
                    buyerId: buyerId,
                    buyerName: 'Arjun R.',
                  ),
                ),
              ],
              child: MaterialApp(
                theme: AppTheme.light,
                darkTheme: AppTheme.dark,
                themeMode: dark ? ThemeMode.dark : ThemeMode.light,
                home: build(),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          await expectMeetsAccessibilityGuidelines(tester);
        });
      }
    }
  }
}
