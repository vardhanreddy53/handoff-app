// Shared Mockito mocks (NFR-15). After changing this list, regenerate with:
//   dart run build_runner build
import 'package:handoff/data/repositories/address_repository.dart';
import 'package:handoff/data/repositories/auth_gateway.dart';
import 'package:handoff/data/repositories/balance_payment_repository.dart';
import 'package:handoff/data/repositories/chat_repository.dart';
import 'package:handoff/data/repositories/deal_repository.dart';
import 'package:handoff/data/repositories/handoff_repository.dart';
import 'package:handoff/data/repositories/history_repository.dart';
import 'package:handoff/data/repositories/item_repository.dart';
import 'package:handoff/data/repositories/move_in_check_repository.dart';
import 'package:handoff/data/repositories/photo_picker.dart';
import 'package:handoff/data/repositories/photo_request_repository.dart';
import 'package:handoff/data/repositories/photo_storage.dart';
import 'package:handoff/data/repositories/places_gateway.dart';
import 'package:handoff/data/repositories/report_repository.dart';
import 'package:handoff/data/repositories/request_repository.dart';
import 'package:handoff/data/repositories/unit_repository.dart';
import 'package:handoff/services/address_service.dart';
import 'package:handoff/data/repositories/user_repository.dart';
import 'package:handoff/services/auth_service.dart';
import 'package:handoff/services/deal_service.dart';
import 'package:handoff/services/browse_service.dart';
import 'package:handoff/services/chat_service.dart';
import 'package:handoff/services/handoff_service.dart';
import 'package:handoff/services/history_service.dart';
import 'package:handoff/services/listing_service.dart';
import 'package:handoff/services/maps_service.dart';
import 'package:handoff/services/move_in_service.dart';
import 'package:handoff/services/payment_service.dart';
import 'package:handoff/services/profile_service.dart';
import 'package:handoff/services/report_service.dart';
import 'package:handoff/services/request_service.dart';
import 'package:handoff/services/vision_service.dart';
import 'package:mockito/annotations.dart';

@GenerateNiceMocks([
  MockSpec<AuthGateway>(),
  MockSpec<UserRepository>(),
  MockSpec<AuthService>(),
  MockSpec<ProfileService>(),
  MockSpec<PlacesGateway>(),
  MockSpec<AddressRepository>(),
  MockSpec<UnitRepository>(),
  MockSpec<HandoffRepository>(),
  MockSpec<AddressService>(),
  MockSpec<ItemRepository>(),
  MockSpec<PhotoRequestRepository>(),
  MockSpec<PhotoStorage>(),
  MockSpec<PhotoPicker>(),
  MockSpec<VisionService>(),
  MockSpec<ListingService>(),
  MockSpec<RequestRepository>(),
  MockSpec<DealRepository>(),
  MockSpec<RequestService>(),
  MockSpec<DealService>(),
  MockSpec<MoveInCheckRepository>(),
  MockSpec<BalancePaymentRepository>(),
  MockSpec<MoveInService>(),
  MockSpec<PaymentService>(),
  MockSpec<HistoryRepository>(),
  MockSpec<HistoryService>(),
  MockSpec<BrowseService>(),
  MockSpec<ChatRepository>(),
  MockSpec<ChatService>(),
  MockSpec<ReportRepository>(),
  MockSpec<ReportService>(),
  MockSpec<MapsService>(),
  MockSpec<HandoffService>(),
])
export 'mocks.mocks.dart';
