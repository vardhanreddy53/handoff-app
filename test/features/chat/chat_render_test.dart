import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/theme/app_theme.dart';
import 'package:handoff/data/models/chat.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/models/message.dart';
import 'package:handoff/data/models/request.dart';
import 'package:handoff/data/models/user.dart';
import 'package:handoff/features/auth/controllers/auth_controller.dart';
import 'package:handoff/features/browse/controllers/item_detail_controller.dart';
import 'package:handoff/features/browse/screens/item_detail_screen.dart';
import 'package:handoff/features/chat/controllers/chat_controller.dart';
import 'package:handoff/features/chat/controllers/chat_list_controller.dart';
import 'package:handoff/features/chat/screens/chat_list_screen.dart';
import 'package:handoff/features/chat/screens/chat_screen.dart';
import 'package:handoff/features/requests/controllers/buyer_request_controller.dart';
import 'package:handoff/services/chat_service.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';

import '../../helpers.dart';
import '../../mocks.dart';
import 'chat_test_data.dart';
import '../../accessibility.dart';

/// The chat screens, and the item page for a buyer in line, render in light
/// and dark themes, at normal and 200% text, on a small phone, without layout
/// errors (NFR-6).
void main() {
  final long = 'Hi Maya! Is the bed frame still available? I move in on Sep 1 and could pick it up '
      'that evening, or any time the weekend before if that works better for you.';

  final screens = <String, Widget Function()>{
    'Chat': () => const ChatScreen(),
    'Chat list': () => const ChatListScreen(),
    'Item page, in line': () => const ItemDetailScreen(ownUnitId: 'addr_2'),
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

          final chat = testChat(
            lastSenderId: chatSellerId,
            shared: {
              chatSellerId: SharedContact(
                phone: '(617) 555-0101',
                email: 'maya.chandrasekaran@northeastern.edu',
                sharedAt: testNow,
              ),
            },
          );
          final chats = MockChatService();
          when(chats.now()).thenReturn(testNow);
          when(chats.watchChat(any)).thenAnswer((_) => Stream.value(chat));
          when(chats.watchMessages(any)).thenAnswer((_) => Stream.value([
                testMessage('m1', text: long),
                testMessage('m2', senderId: chatSellerId, text: 'Yes! Sep 1 evening works.', minutes: 5),
                Message(
                  id: 'm3',
                  chatId: chat.id,
                  senderId: chatSellerId,
                  text: 'Maya shared their number.',
                  kind: MessageKind.contactShared,
                  sentAt: testNow.add(const Duration(minutes: 6)),
                ),
              ]));
          when(chats.watchMine(any)).thenAnswer((_) => Stream.value([
                chat,
                testChat(id: 'i8_u1', lastSenderId: chatBuyerId, preview: long),
              ]));

          final browse = MockBrowseService();
          when(browse.now()).thenReturn(testNow);
          when(browse.watchItem(any)).thenAnswer((_) => Stream<Item?>.error(Exception('permission-denied')));
          final requests = MockRequestService();
          when(requests.watchMine(any, any)).thenAnswer((_) =>
              Stream.value(testRequest(buyerId: chatBuyerId, status: RequestStatus.queued, queuePosition: 3)));

          final authService = MockAuthService();
          final users = StreamController<User?>();
          when(authService.authChanges()).thenAnswer((_) => users.stream);
          final auth = AuthController(authService);
          addTearDown(auth.dispose);
          addTearDown(users.close);
          users.add(testUser(phone: '617-555-0100'));

          await tester.pumpWidget(
            MultiProvider(
              providers: [
                ChangeNotifierProvider.value(value: auth),
                Provider<ChatService>.value(value: chats),
                ChangeNotifierProvider(create: (_) => ChatController(chats, chatId: chat.id, userId: chatBuyerId)),
                ChangeNotifierProvider(create: (_) => ChatListController(chats, userId: chatBuyerId)),
                ChangeNotifierProvider(
                  create: (_) => ItemDetailController(browse, MockListingService(), MockReportService(), itemId: 'i1', userId: chatBuyerId),
                ),
                ChangeNotifierProvider(
                  create: (_) =>
                      BuyerRequestController(requests, itemId: 'i1', buyerId: chatBuyerId, buyerName: 'Arjun R.'),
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
