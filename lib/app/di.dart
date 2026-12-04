import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../core/theme/theme_controller.dart';

import '../data/repositories/address_repository.dart';
import '../data/repositories/balance_payment_repository.dart';
import '../data/repositories/chat_repository.dart';
import '../data/repositories/deal_repository.dart';
import '../data/repositories/draft_writer.dart';
import '../data/repositories/auth_gateway.dart';
import '../data/repositories/handoff_repository.dart';
import '../data/repositories/history_repository.dart';
import '../data/repositories/item_detector.dart';
import '../data/repositories/item_repository.dart';
import '../data/repositories/move_in_check_repository.dart';
import '../data/repositories/photo_picker.dart';
import '../data/repositories/photo_request_repository.dart';
import '../data/repositories/photo_storage.dart';
import '../data/repositories/places_gateway.dart';
import '../data/repositories/report_repository.dart';
import '../data/repositories/request_repository.dart';
import '../data/repositories/unit_repository.dart';
import '../data/repositories/user_repository.dart';
import '../features/auth/controllers/auth_controller.dart';
import '../features/profile/controllers/profile_controller.dart';
import '../services/address_service.dart';
import '../services/auth_service.dart';
import '../services/deal_service.dart';
import '../services/browse_service.dart';
import '../services/chat_service.dart';
import '../services/handoff_service.dart';
import '../services/history_service.dart';
import '../services/listing_service.dart';
import '../services/maps_service.dart';
import '../services/move_in_service.dart';
import '../services/payment_service.dart';
import '../services/profile_service.dart';
import '../services/report_service.dart';
import '../services/request_service.dart';
import '../services/vision_service.dart';
import 'firebase_setup.dart';

/// Registers repositories, services, and app-wide controllers.
///
/// Order matters: each provider can read the ones above it. Add new
/// repositories under "Repositories" and new services under "Services".
List<SingleChildWidget> buildProviders() {
  return [
    // Repositories (the only layer that touches Firebase)
    Provider<AuthGateway>(
      create: (_) => FirebaseAuthGateway(
        auth: fb.FirebaseAuth.instance,
        functions: FirebaseFunctions.instanceFor(region: functionsRegion),
      ),
    ),
    Provider<UserRepository>(create: (_) => FirestoreUserRepository(FirebaseFirestore.instance)),
    Provider<PlacesGateway>(create: (_) => _placesGateway()),
    Provider<AddressRepository>(create: (_) => FirestoreAddressRepository(FirebaseFirestore.instance)),
    Provider<UnitRepository>(create: (_) => FirestoreUnitRepository(FirebaseFirestore.instance)),
    Provider<HandoffRepository>(create: (_) => FirestoreHandoffRepository(FirebaseFirestore.instance)),
    Provider<ItemRepository>(create: (_) => FirestoreItemRepository(FirebaseFirestore.instance)),
    Provider<RequestRepository>(create: (_) => FirestoreRequestRepository(FirebaseFirestore.instance)),
    Provider<DealRepository>(create: (_) => FirestoreDealRepository(FirebaseFirestore.instance)),
    Provider<HistoryRepository>(create: (_) => FirestoreHistoryRepository(FirebaseFirestore.instance)),
    Provider<MoveInCheckRepository>(create: (_) => FirestoreMoveInCheckRepository(FirebaseFirestore.instance)),
    Provider<BalancePaymentRepository>(create: (_) => FirestoreBalancePaymentRepository(FirebaseFirestore.instance)),
    Provider<ChatRepository>(create: (_) => FirestoreChatRepository(FirebaseFirestore.instance)),
    Provider<ReportRepository>(create: (_) => FirestoreReportRepository(FirebaseFirestore.instance)),
    Provider<PhotoRequestRepository>(create: (_) => FirestorePhotoRequestRepository(FirebaseFirestore.instance)),
    Provider<PhotoStorage>(create: (_) => FirebasePhotoStorage(FirebaseStorage.instance)),
    Provider<PhotoPicker>(create: (_) => DevicePhotoPicker()),
    Provider<VisionService>(
      create: (_) => OnDeviceVisionService(
        detector: MlKitItemDetector(),
        writer: GemmaDraftWriter(
          // `--dart-define=GEMMA_MODEL_URL=...` downloads from elsewhere, for testing.
          modelUrl: () async => const String.fromEnvironment('GEMMA_MODEL_URL').isNotEmpty
              ? const String.fromEnvironment('GEMMA_MODEL_URL')
              : FirebaseStorage.instance.ref(GemmaDraftWriter.storagePath).getDownloadURL(),
        ),
      ),
    ),

    // Services
    Provider<AuthService>(
      create: (context) => AuthService(gateway: context.read<AuthGateway>(), users: context.read<UserRepository>()),
    ),
    Provider<ProfileService>(create: (context) => ProfileService(users: context.read<UserRepository>())),
    Provider<AddressService>(
      create: (context) => AddressService(
        places: context.read<PlacesGateway>(),
        addresses: context.read<AddressRepository>(),
        units: context.read<UnitRepository>(),
        handoffs: context.read<HandoffRepository>(),
      ),
    ),
    Provider<BrowseService>(
      create: (context) => BrowseService(
        items: context.read<ItemRepository>(),
        handoffs: context.read<HandoffRepository>(),
        users: context.read<UserRepository>(),
      ),
    ),
    Provider<RequestService>(
      create: (context) => RequestService(
        requests: context.read<RequestRepository>(),
        deals: context.read<DealRepository>(),
        handoffs: context.read<HandoffRepository>(),
      ),
    ),
    Provider<DealService>(create: (context) => DealService(deals: context.read<DealRepository>())),
    Provider<MoveInService>(
      create: (context) => MoveInService(
        deals: context.read<DealRepository>(),
        checks: context.read<MoveInCheckRepository>(),
        handoffs: context.read<HandoffRepository>(),
        storage: context.read<PhotoStorage>(),
      ),
    ),
    Provider<HistoryService>(create: (context) => HistoryService(history: context.read<HistoryRepository>())),
    Provider<PaymentService>(
      create: (context) => PaymentService(
        deals: context.read<DealRepository>(),
        payments: context.read<BalancePaymentRepository>(),
      ),
    ),
    Provider<MapsService>(create: (context) => MapsService(addresses: context.read<AddressRepository>())),
    Provider<ReportService>(create: (context) => ReportService(reports: context.read<ReportRepository>())),
    Provider<ChatService>(
      create: (context) => ChatService(chats: context.read<ChatRepository>(), handoffs: context.read<HandoffRepository>()),
    ),
    Provider<ListingService>(
      create: (context) => ListingService(
        items: context.read<ItemRepository>(),
        photoRequests: context.read<PhotoRequestRepository>(),
        handoffs: context.read<HandoffRepository>(),
        storage: context.read<PhotoStorage>(),
        vision: context.read<VisionService>(),
      ),
    ),
    Provider<HandoffService>(
      create: (context) => HandoffService(
        handoffs: context.read<HandoffRepository>(),
        items: context.read<ItemRepository>(),
        requests: context.read<RequestRepository>(),
        deals: context.read<DealRepository>(),
        listings: context.read<ListingService>(),
        requestService: context.read<RequestService>(),
      ),
    ),

    // App-wide controllers
    // Light, dark, or the phone's setting, chosen in Profile (NFR-6).
    ChangeNotifierProvider<ThemeController>(create: (_) => ThemeController()),
    ChangeNotifierProvider<AuthController>(create: (context) => AuthController(context.read<AuthService>())),
    ChangeNotifierProvider<ProfileController>(
      create: (context) => ProfileController(context.read<ProfileService>()),
    ),
  ];
}

/// Google Places needs an API key: `flutter run --dart-define=MAPS_API_KEY=...`.
/// Without one, a few sample Boston addresses are offered instead, so the
/// address flow still works in development.
PlacesGateway _placesGateway() {
  const key = String.fromEnvironment('MAPS_API_KEY');
  if (key.isNotEmpty) return GooglePlacesGateway(apiKey: key);
  debugPrint('MAPS_API_KEY is not set. Address search uses sample addresses.');
  return const DemoPlacesGateway();
}
