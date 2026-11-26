import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/widgets/coming_soon_view.dart';
import '../core/widgets/loading_view.dart';
import '../data/models/handoff.dart';
import '../features/address/controllers/address_controller.dart';
import '../features/address/screens/add_address_screen.dart';
import '../features/advance/controllers/advance_controller.dart';
import '../features/advance/screens/confirm_advance_screen.dart';
import '../features/advance/screens/send_advance_screen.dart';
import '../features/auth/controllers/auth_controller.dart';
import '../features/browse/controllers/browse_controller.dart';
import '../features/browse/controllers/item_detail_controller.dart';
import '../features/browse/screens/browse_screen.dart';
import '../features/browse/screens/item_detail_screen.dart';
import '../features/chat/controllers/chat_controller.dart';
import '../features/chat/controllers/chat_list_controller.dart';
import '../features/chat/screens/chat_list_screen.dart';
import '../features/chat/screens/chat_screen.dart';
import '../features/auth/screens/complete_profile_screen.dart';
import '../features/auth/screens/enter_code_screen.dart';
import '../features/auth/screens/finish_sign_in_screen.dart';
import '../features/auth/screens/sign_in_screen.dart';
import '../features/home/controllers/home_controller.dart';
import '../features/home/screens/home_screen.dart';
import '../features/listing/controllers/listing_controller.dart';
import '../features/listing/controllers/manage_item_controller.dart';
import '../features/listing/screens/listing_flow_screen.dart';
import '../features/listing/screens/manage_item_screen.dart';
import '../features/my_items/controllers/my_items_controller.dart';
import '../features/my_items/screens/my_items_screen.dart';
import '../features/move_in/controllers/balance_controller.dart';
import '../features/move_in/controllers/move_in_controller.dart';
import '../features/move_in/screens/confirm_balance_screen.dart';
import '../features/move_in/screens/move_in_check_screen.dart';
import '../features/move_in/screens/pay_balance_screen.dart';
import '../features/requests/controllers/buyer_request_controller.dart';
import '../features/requests/controllers/offer_accepted_controller.dart';
import '../features/requests/controllers/requests_controller.dart';
import '../features/requests/screens/offer_accepted_screen.dart';
import '../features/requests/screens/requests_screen.dart';
import '../features/profile/screens/alert_settings_screen.dart';
import '../features/profile/screens/edit_profile_screen.dart';
import '../features/profile/controllers/history_controller.dart';
import '../features/profile/screens/help_screen.dart';
import '../features/profile/screens/history_screen.dart';
import '../features/profile/screens/profile_screen.dart';
import '../data/repositories/photo_picker.dart';
import '../services/address_service.dart';
import '../services/browse_service.dart';
import '../services/chat_service.dart';
import '../services/deal_service.dart';
import '../services/history_service.dart';
import '../services/listing_service.dart';
import '../services/move_in_service.dart';
import '../services/payment_service.dart';
import '../services/profile_service.dart';
import '../services/report_service.dart';
import '../services/request_service.dart';
import 'routes.dart';

/// Decides where to send the user before any screen opens.
///
/// Kept as a plain function so the rules can be unit tested without a widget tree.
String? authRedirect({
  required AuthStatus status,
  required Uri uri,
  required bool Function(String link) isSignInLink,
}) {
  final path = uri.path;

  // An email sign-in link opened the app (FR-1): finish signing in.
  if (path != Routes.finishSignIn && isSignInLink(uri.toString())) {
    return Uri(path: Routes.finishSignIn, queryParameters: {'link': uri.toString()}).toString();
  }

  switch (status) {
    case AuthStatus.unknown:
      return (path == Routes.splash || path == Routes.finishSignIn) ? null : Routes.splash;
    case AuthStatus.signedOut:
      // Nothing is open until the email is verified (US-1).
      return Routes.public.contains(path) ? null : Routes.signIn;
    case AuthStatus.needsProfile:
      return (path == Routes.completeProfile || path == Routes.help) ? null : Routes.completeProfile;
    case AuthStatus.signedIn:
      final onAuthScreen = path == Routes.splash || path == Routes.completeProfile ||
          (Routes.public.contains(path) && path != Routes.help);
      return onAuthScreen ? Routes.home : null;
  }
}

GoRouter createRouter(AuthController auth) {
  return GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: auth.statusListenable,
    redirect: (context, state) =>
        authRedirect(status: auth.status, uri: state.uri, isSignInLink: auth.isSignInLink),
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const Scaffold(body: LoadingView())),
      GoRoute(path: Routes.signIn, builder: (_, _) => const SignInScreen()),
      GoRoute(path: Routes.enterCode, builder: (_, _) => const EnterCodeScreen()),
      GoRoute(
        path: Routes.finishSignIn,
        builder: (_, state) => FinishSignInScreen(link: state.uri.queryParameters['link'] ?? ''),
      ),
      GoRoute(path: Routes.help, builder: (_, _) => const HelpScreen()),
      GoRoute(path: Routes.completeProfile, builder: (_, _) => const CompleteProfileScreen()),
      // The address flow (US-2). `?role=moving-out` or `?role=moving-in`.
      GoRoute(
        path: Routes.newHandoff,
        builder: (context, state) => ChangeNotifierProvider(
          create: (_) => AddressController(
            context.read<AddressService>(),
            role: HandoffRole.fromRouteParam(state.uri.queryParameters['role']),
          ),
          child: const AddAddressScreen(),
        ),
      ),
      // Adding an item (US-3): `?handoff=<id>` for a new item, or `?draft=<itemId>` to finish one.
      GoRoute(
        path: Routes.newItem,
        builder: (context, state) => ChangeNotifierProvider(
          create: (_) => ListingController(
            context.read<ListingService>(),
            context.read<PhotoPicker>(),
            userId: auth.user?.id ?? '',
            handoffId: state.uri.queryParameters['handoff'],
            draftId: state.uri.queryParameters['draft'],
          ),
          child: const ListingFlowScreen(),
        ),
      ),
      // Chats (FR-36), over the tabs. `?item=<id>` lists the seller's chats on one item.
      GoRoute(
        path: Routes.chats,
        builder: (context, state) => ChangeNotifierProvider(
          create: (_) => ChatListController(
            context.read<ChatService>(),
            userId: auth.user?.id ?? '',
            itemId: state.uri.queryParameters['item'],
          ),
          child: ChatListScreen(forItem: state.uri.queryParameters['item'] != null),
        ),
      ),
      GoRoute(
        path: '/chat/:chatId',
        builder: (context, state) => ChangeNotifierProvider(
          create: (_) => ChatController(
            context.read<ChatService>(),
            chatId: state.pathParameters['chatId'] ?? '',
            userId: auth.user?.id ?? '',
          ),
          child: const ChatScreen(),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => _TabShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.home,
              builder: (context, _) => ChangeNotifierProvider(
                create: (_) => HomeController(context.read<AddressService>(), userId: auth.user?.id ?? ''),
                child: const HomeScreen(),
              ),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.browse,
              builder: (context, _) => ChangeNotifierProvider(
                create: (_) => BrowseController(
                  context.read<BrowseService>(),
                  context.read<ProfileService>(),
                  userId: auth.user?.id ?? '',
                  savedSort: auth.user?.savedBrowseSort,
                ),
                child: const BrowseScreen(),
              ),
              routes: [
                // One item a buyer is looking at (FR-14).
                GoRoute(
                  path: 'item/:itemId',
                  builder: (context, state) => MultiProvider(
                    providers: [
                      ChangeNotifierProvider(
                        create: (_) => ItemDetailController(
                          context.read<BrowseService>(),
                          context.read<ListingService>(),
                          context.read<ReportService>(),
                          itemId: state.pathParameters['itemId'] ?? '',
                          userId: auth.user?.id ?? '',
                        ),
                      ),
                      // The buyer's own request on this item (FR-15, FR-16).
                      ChangeNotifierProvider(
                        create: (_) => BuyerRequestController(
                          context.read<RequestService>(),
                          itemId: state.pathParameters['itemId'] ?? '',
                          buyerId: auth.user?.id ?? '',
                          buyerName: auth.user?.name ?? '',
                        ),
                      ),
                    ],
                    child: ItemDetailScreen(ownUnitId: state.uri.queryParameters['unit']),
                  ),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.myItems,
              builder: (context, state) => ChangeNotifierProvider(
                create: (_) => MyItemsController(
                  context.read<ListingService>(),
                  context.read<AddressService>(),
                  context.read<RequestService>(),
                  context.read<DealService>(),
                  context.read<PaymentService>(),
                  userId: auth.user?.id ?? '',
                ),
                child: MyItemsScreen(initialTab: MyItemsTab.fromParam(state.uri.queryParameters['tab'])),
              ),
              routes: [
                // The seller's page for one item (FR-11, FR-12).
                GoRoute(
                  path: 'item/:itemId',
                  builder: (context, state) => ChangeNotifierProvider(
                    create: (_) => ManageItemController(
                      context.read<ListingService>(),
                      context.read<PhotoPicker>(),
                      itemId: state.pathParameters['itemId'] ?? '',
                      userId: auth.user?.id ?? '',
                    ),
                    child: const ManageItemScreen(),
                  ),
                  routes: [
                    // Every request on the item: counter, accept, next in line (FR-16 to FR-19).
                    GoRoute(
                      path: 'requests',
                      builder: (context, state) => ChangeNotifierProvider(
                        create: (_) => RequestsController(
                          context.read<RequestService>(),
                          context.read<DealService>(),
                          context.read<ListingService>(),
                          context.read<ProfileService>(),
                          itemId: state.pathParameters['itemId'] ?? '',
                          sellerId: auth.user?.id ?? '',
                          sellerName: auth.user?.name ?? '',
                          savedSort: auth.user?.savedRequestSort,
                        ),
                        child: const RequestsScreen(),
                      ),
                    ),
                  ],
                ),
                // The move-in check, then paying each seller (FR-26, FR-28).
                GoRoute(
                  path: 'move-in/:handoffId',
                  builder: (context, state) => ChangeNotifierProvider(
                    create: (_) => MoveInController(
                      context.read<MoveInService>(),
                      context.read<PhotoPicker>(),
                      buyerHandoffId: state.pathParameters['handoffId'] ?? '',
                      buyerId: auth.user?.id ?? '',
                      buyerName: auth.user?.name ?? '',
                    ),
                    child: const MoveInCheckScreen(),
                  ),
                  routes: [
                    GoRoute(
                      path: 'pay',
                      builder: (context, state) => ChangeNotifierProvider(
                        create: (_) => BalanceController(
                          context.read<PaymentService>(),
                          buyerId: auth.user?.id ?? '',
                          buyerHandoffId: state.pathParameters['handoffId'] ?? '',
                        ),
                        child: const PayBalanceScreen(),
                      ),
                    ),
                  ],
                ),
                // The seller confirms a buyer's balance (FR-28).
                GoRoute(
                  path: 'balance/:paymentId',
                  builder: (context, state) => ChangeNotifierProvider(
                    create: (_) => ConfirmBalanceController(
                      context.read<PaymentService>(),
                      paymentId: state.pathParameters['paymentId'] ?? '',
                      sellerId: auth.user?.id ?? '',
                    ),
                    child: const ConfirmBalanceScreen(),
                  ),
                ),
                // After the seller accepts: confirm, pass, or cancel (FR-20, FR-42).
                GoRoute(
                  path: 'deal/:dealId',
                  builder: (context, state) => ChangeNotifierProvider(
                    create: (_) => OfferAcceptedController(
                      context.read<DealService>(),
                      dealId: state.pathParameters['dealId'] ?? '',
                      userId: auth.user?.id ?? '',
                    ),
                    child: const OfferAcceptedScreen(),
                  ),
                  routes: [
                    // The buyer sends the advance (wireframe 08, FR-21).
                    GoRoute(
                      path: 'advance',
                      builder: (context, state) => ChangeNotifierProvider(
                        create: (_) => AdvanceController(
                          context.read<DealService>(),
                          dealId: state.pathParameters['dealId'] ?? '',
                          userId: auth.user?.id ?? '',
                        ),
                        child: const SendAdvanceScreen(),
                      ),
                    ),
                    // The seller answers a change request or checks a sent advance (FR-21).
                    GoRoute(
                      path: 'confirm',
                      builder: (context, state) => ChangeNotifierProvider(
                        create: (_) => AdvanceController(
                          context.read<DealService>(),
                          dealId: state.pathParameters['dealId'] ?? '',
                          userId: auth.user?.id ?? '',
                        ),
                        child: const ConfirmAdvanceScreen(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.alerts, builder: (_, _) => const ComingSoonView(title: 'Alerts', showAppBar: false)),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.profile,
              builder: (_, _) => const ProfileScreen(),
              routes: [
                GoRoute(path: 'edit', builder: (_, _) => const EditProfileScreen()),
                GoRoute(path: 'alerts', builder: (_, _) => const AlertSettingsScreen()),
                // Past handoffs with every item bought, sold, or expired (FR-39).
                GoRoute(
                  path: 'history',
                  builder: (context, _) => ChangeNotifierProvider(
                    create: (_) => HistoryController(context.read<HistoryService>(), userId: auth.user?.id ?? ''),
                    child: const HistoryScreen(),
                  ),
                ),
              ],
            ),
          ]),
        ],
      ),
    ],
  );
}

/// The bottom tab bar that stays on screen across Home, Browse, My items, Alerts, and Profile.
class _TabShell extends StatelessWidget {
  const _TabShell({required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (index) => shell.goBranch(index, initialLocation: index == shell.currentIndex),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.search), label: 'Browse'),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'My items',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_outlined),
            selectedIcon: Icon(Icons.notifications),
            label: 'Alerts',
          ),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
