// Shared Mockito mocks (NFR-15). After changing this list, regenerate with:
//   dart run build_runner build
import 'package:handoff/data/repositories/auth_gateway.dart';
import 'package:handoff/data/repositories/user_repository.dart';
import 'package:handoff/services/auth_service.dart';
import 'package:handoff/services/profile_service.dart';
import 'package:mockito/annotations.dart';

@GenerateNiceMocks([
  MockSpec<AuthGateway>(),
  MockSpec<UserRepository>(),
  MockSpec<AuthService>(),
  MockSpec<ProfileService>(),
])
export 'mocks.mocks.dart';
