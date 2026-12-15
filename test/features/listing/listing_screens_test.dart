import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:handoff/core/theme/app_theme.dart';
import 'package:handoff/data/models/ai_draft.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/models/photo_request.dart';
import 'package:handoff/data/repositories/photo_picker.dart';
import 'package:handoff/features/listing/controllers/listing_controller.dart';
import 'package:handoff/features/listing/controllers/manage_item_controller.dart';
import 'package:handoff/features/listing/screens/listing_flow_screen.dart';
import 'package:handoff/features/listing/screens/manage_item_screen.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';

import '../../helpers.dart';
import '../../mocks.dart';
import '../../accessibility.dart';

/// Shows [screen] with [controller] at a phone size, in the given theme and text scale.
Future<void> pumpWith<T extends ChangeNotifier>(
  WidgetTester tester,
  T controller,
  Widget screen, {
  bool dark = false,
  double scale = 1,
}) async {
  tester.view.physicalSize = const Size(360 * 3, 690 * 3);
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, _) => ChangeNotifierProvider<T>.value(value: controller, child: screen)),
    GoRoute(path: '/my-items', builder: (_, state) => Text('My items ${state.uri.queryParameters['tab']}')),
  ]);
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    routerConfig: router,
  ));
  await tester.pumpAndSettle();
}

void main() {
  late MockListingService service;
  late MockPhotoPicker picker;

  setUp(() {
    service = MockListingService();
    picker = MockPhotoPicker();
    when(service.sellerHandoff('u1', 'h1')).thenAnswer((_) async => testHandoff());
    when(picker.pick(any, limit: anyNamed('limit'))).thenAnswer((_) async => [testLocalPhoto()]);
  });

  ListingController newListing() {
    final c = ListingController(service, picker, userId: 'u1', handoffId: 'h1');
    addTearDown(c.dispose);
    return c;
  }

  void stubDraft(Item item) => when(service.createDraft(
        userId: anyNamed('userId'),
        handoffId: anyNamed('handoffId'),
        photos: anyNamed('photos'),
      )).thenAnswer((_) async => item);

  /// Drives a new listing to [step] using the mocks.
  Future<ListingController> listingAt(WidgetTester tester, ListingStep step) async {
    final failed = step == ListingStep.failed;
    stubDraft(failed ? testItem(draft: AiDraft.failed(modelName: 'm', message: 'No.', createdAt: testNow)) : testItem());
    when(service.publish(any, userId: anyNamed('userId')))
        .thenAnswer((inv) async => (inv.positionalArguments.first as Item)..status = ItemStatus.available);
    final c = newListing();
    await tester.pump();
    if (step == ListingStep.photos) return c;
    await c.pickPhotos(PhotoSource.camera);
    await c.createDraft();
    if (step == ListingStep.published) {
      c
        ..edit((i) => i.aiDraft!.fields.forEach((f) => f.confirm()))
        ..edit((i) => i.setCondition(ItemCondition.good))
        ..edit((i) => i.updatePrice(4000));
      await c.publish();
    }
    return c;
  }

  // Every step renders without layout errors in both themes and at 200% text (NFR-6).
  for (final step in [ListingStep.photos, ListingStep.failed, ListingStep.review, ListingStep.published]) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('${step.name} renders and meets accessibility guidelines (${dark ? 'dark' : 'light'}, ${scale}x text)', (tester) async {
          final c = await listingAt(tester, step);
          expect(c.step, step);
          await pumpWith(tester, c, const ListingFlowScreen(), dark: dark, scale: scale);
          expect(tester.takeException(), isNull);
          await expectMeetsAccessibilityGuidelines(tester);
        });
      }
    }
  }

  testWidgets('photos: pick from the gallery, then Next is enabled (FR-8)', (tester) async {
    final c = newListing();
    await pumpWith(tester, c, const ListingFlowScreen());
    expect(find.text('Add up to 5 photos'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Next: review item')).onPressed, isNull);

    await tester.ensureVisible(find.text('Choose from gallery'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from gallery'));
    await tester.pumpAndSettle();

    expect(c.photos, hasLength(1));
    expect(find.text('1 of 5 photos', skipOffstage: false), findsOneWidget);
    expect(find.byTooltip('Remove photo 1'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Next: review item')).onPressed, isNotNull);
  });

  testWidgets('photos: shows the drafting model download until it finishes', (tester) async {
    final progress = StreamController<int?>.broadcast();
    addTearDown(progress.close);
    when(service.draftingPercent).thenReturn(35);
    when(service.draftingProgress).thenAnswer((_) => progress.stream);
    await pumpWith(tester, newListing(), const ListingFlowScreen());
    expect(find.text('Getting the item recognizer ready: 35%', skipOffstage: false), findsOneWidget);

    progress.add(null);
    await tester.pumpAndSettle();
    expect(find.textContaining('Getting the item recognizer ready', skipOffstage: false), findsNothing);
  });

  testWidgets('photos: the download note fits in dark mode at 2x text', (tester) async {
    when(service.draftingPercent).thenReturn(35);
    await pumpWith(tester, newListing(), const ListingFlowScreen(), dark: true, scale: 2);
    await tester.scrollUntilVisible(find.text('Getting the item recognizer ready: 35%'), 200);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectMeetsAccessibilityGuidelines(tester);
  });

  testWidgets('leaving with unsaved photos asks first', (tester) async {
    final c = newListing();
    await pumpWith(tester, c, const ListingFlowScreen());
    await tester.tap(find.text('Take photo'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.text('Leave without saving?'), findsOneWidget);

    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();
    expect(find.text('My items selling'), findsOneWidget);
  });

  testWidgets('review: confirm each yellow field, set condition and price, then publish (FR-9, FR-10)', (tester) async {
    final c = await listingAt(tester, ListingStep.review);
    await pumpWith(tester, c, const ListingFlowScreen());

    expect(find.text('AI filled the yellow fields. Check each one before publishing.'), findsOneWidget);
    expect(find.text('Not sure'), findsOneWidget, reason: 'category confidence is 0.5');
    expect(find.text('Confirm 3 fields to publish'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Title looks right'));
    await tester.pump();
    expect(find.text('Confirm 2 fields to publish'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Category looks right'));
    await tester.pump();
    await tester.enterText(find.widgetWithText(TextField, 'Metal frame with slats.'), 'Metal frame, no squeaks.');
    await tester.pump();
    expect(find.text('Pick a condition to publish'), findsOneWidget);
    expect(find.text('AI filled the yellow fields. Check each one before publishing.'), findsNothing);

    await tester.ensureVisible(find.text('Good'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Good'));
    await tester.pump();
    expect(find.text('Set a price to publish'), findsOneWidget);

    final price = find.byWidgetPredicate((w) => w is TextField && w.decoration?.prefixText == r'$ ');
    await tester.enterText(price, '40.555');
    await tester.pump();
    expect(find.text('Enter a price like 40 or 12.50.'), findsOneWidget);
    await tester.enterText(price, '40');
    await tester.pump();
    expect(find.text('You set the price. Handoff never suggests one.'), findsOneWidget);

    await tester.tap(find.text('Publish item'));
    await tester.pumpAndSettle();
    final published = verify(service.publish(captureAny, userId: 'u1')).captured.single as Item;
    expect(published.priceCents, 4000);
    expect(published.description, 'Metal frame, no squeaks.');
    expect(find.text('Your item is listed'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('My items selling'), findsOneWidget);
  });

  testWidgets('the Free switch disables the price and allows publishing', (tester) async {
    final c = await listingAt(tester, ListingStep.review);
    c
      ..edit((i) => i.aiDraft!.fields.forEach((f) => f.confirm()))
      ..edit((i) => i.setCondition(ItemCondition.fair));
    await pumpWith(tester, c, const ListingFlowScreen());

    await tester.ensureVisible(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(c.item!.isFree, isTrue);
    expect(find.text('Publish item'), findsOneWidget);
  });

  testWidgets('picking a category from the list', (tester) async {
    final c = await listingAt(tester, ListingStep.review);
    await pumpWith(tester, c, const ListingFlowScreen());

    await tester.tap(find.bySemanticsLabel(RegExp('^Category, Bed')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Desk'));
    await tester.pumpAndSettle();

    expect(c.item!.category, ItemCategory.desk);
    expect(c.item!.aiDraft!.field(AiDraft.categoryField)!.confirmed, isTrue);
  });

  testWidgets('Other asks what kind of item it is, and publish waits for it', (tester) async {
    final c = await listingAt(tester, ListingStep.review);
    c
      ..edit((i) => i.aiDraft!.fields.forEach((f) => f.confirm()))
      ..edit((i) => i.setCondition(ItemCondition.fair))
      ..edit((i) => i.setFree(true));
    await pumpWith(tester, c, const ListingFlowScreen());
    expect(find.text('What kind of item is it?'), findsNothing);

    Future<void> pick(String category) async {
      await tester.tap(find.bySemanticsLabel(RegExp('^Category, ')));
      await tester.pumpAndSettle();
      // The sheet builds rows as they scroll in; Other is the last one.
      final row = find.widgetWithText(RadioListTile<ItemCategory>, category);
      await tester.scrollUntilVisible(row, 100,
          scrollable: find.descendant(of: find.byType(BottomSheet), matching: find.byType(Scrollable)));
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
    }

    await pick('Other');
    expect(find.text('What kind of item is it?'), findsOneWidget);
    expect(c.publishLabel, 'Say what kind of item it is to publish');
    expect(c.canPublish, isFalse);

    await tester.enterText(find.widgetWithText(TextField, 'For example: Bike, Printer, or Rug'), 'Bike');
    await tester.pump();
    expect(c.item!.otherCategory, 'Bike');
    expect(c.canPublish, isTrue);

    await pick('Desk');
    expect(find.text('What kind of item is it?'), findsNothing);
    expect(c.item!.otherCategory, isEmpty);
  });

  testWidgets('recognition failed: fill in by hand opens an empty form', (tester) async {
    final c = await listingAt(tester, ListingStep.failed);
    await pumpWith(tester, c, const ListingFlowScreen());
    expect(find.text("We couldn't recognize this item"), findsOneWidget);
    expect(find.textContaining('Your photos are saved.'), findsOneWidget);

    await tester.tap(find.text('Fill in by hand'));
    await tester.pumpAndSettle();
    expect(find.text('Add a title to publish'), findsOneWidget);
    expect(find.text('Not sure'), findsNothing);
  });

  testWidgets('leaving a draft offers to keep it', (tester) async {
    final c = await listingAt(tester, ListingStep.review);
    await pumpWith(tester, c, const ListingFlowScreen());

    // The system back gesture.
    await tester.state<NavigatorState>(find.byType(Navigator).first).maybePop();
    await tester.pumpAndSettle();
    expect(find.text('Keep this draft?'), findsOneWidget);
    await tester.tap(find.text('Keep draft'));
    await tester.pumpAndSettle();
    verify(service.saveDraft(any, userId: 'u1')).called(1);
    expect(find.text('My items selling'), findsOneWidget);
  });

  group('Manage item (FR-11, FR-12)', () {
    late StreamController<Item?> itemStream;
    late StreamController<List<PhotoRequest>> requestStream;

    setUp(() {
      itemStream = StreamController<Item?>.broadcast();
      requestStream = StreamController<List<PhotoRequest>>.broadcast();
      when(service.watchItem('i1')).thenAnswer((_) => itemStream.stream);
      when(service.watchPhotoRequests(any)).thenAnswer((_) => requestStream.stream);
    });

    tearDown(() {
      itemStream.close();
      requestStream.close();
    });

    Future<ManageItemController> manage(WidgetTester tester, Item item, {bool dark = false, double scale = 1}) async {
      final c = ManageItemController(service, picker, itemId: 'i1', userId: 'u1');
      addTearDown(c.dispose);
      itemStream.add(item);
      await tester.pump();
      await pumpWith(tester, c, const ManageItemScreen(), dark: dark, scale: scale);
      return c;
    }

    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('renders and meets accessibility guidelines (${dark ? 'dark' : 'light'}, ${scale}x text)', (tester) async {
          await manage(tester, testItem(published: true), dark: dark, scale: scale);
          requestStream.add([
            PhotoRequest(id: 'r1', itemId: 'i1', sellerId: 'u1', buyerId: 'u2', note: 'The back', createdAt: testNow),
          ]);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await expectMeetsAccessibilityGuidelines(tester);
          expect(find.text('A buyer asked for more photos'), findsOneWidget);
          expect(find.text('"The back"'), findsOneWidget);
        });
      }
    }

    testWidgets('reprice and save', (tester) async {
      await manage(tester, testItem(published: true));
      expect(find.textContaining('Listed Aug 20'), findsOneWidget);
      final save = find.widgetWithText(FilledButton, 'Save changes');
      expect(tester.widget<FilledButton>(save).onPressed, isNull);

      final price = find.byWidgetPredicate((w) => w is TextField && w.decoration?.prefixText == r'$ ');
      await tester.enterText(price, '30');
      await tester.pump();
      await tester.tap(save);
      await tester.pumpAndSettle();

      final saved = verify(service.saveChanges(captureAny, userId: 'u1')).captured.single as Item;
      expect(saved.priceCents, 3000);
      expect(find.text('Changes saved.'), findsOneWidget);
    });

    testWidgets('remove asks first, then goes back to My items', (tester) async {
      await manage(tester, testItem(published: true));
      await tester.scrollUntilVisible(find.text('Remove item'), 200, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove item'));
      await tester.pumpAndSettle();
      expect(find.text('Remove this item?'), findsOneWidget);

      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      verify(service.removeItem(any, userId: 'u1')).called(1);
      expect(find.text('My items selling'), findsOneWidget);
    });

    testWidgets('a sold item is locked', (tester) async {
      await manage(tester, testItem(published: true)..status = ItemStatus.sold);
      expect(find.text("This item is sold. Its price and details can't be changed."), findsOneWidget);
      expect(find.text('Save changes'), findsNothing);
      expect(find.text('Remove item', skipOffstage: false), findsNothing);
    });
  });
}
