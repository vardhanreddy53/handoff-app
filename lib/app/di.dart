import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../data/repositories/auth_gateway.dart';
import '../data/repositories/user_repository.dart';
import '../features/auth/controllers/auth_controller.dart';
import '../features/profile/controllers/profile_controller.dart';
import '../services/auth_service.dart';
import '../services/profile_service.dart';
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

    // Services
    Provider<AuthService>(
      create: (context) => AuthService(gateway: context.read<AuthGateway>(), users: context.read<UserRepository>()),
    ),
    Provider<ProfileService>(create: (context) => ProfileService(users: context.read<UserRepository>())),

    // App-wide controllers
    ChangeNotifierProvider<AuthController>(create: (context) => AuthController(context.read<AuthService>())),
    ChangeNotifierProvider<ProfileController>(
      create: (context) => ProfileController(context.read<ProfileService>()),
    ),
  ];
}
