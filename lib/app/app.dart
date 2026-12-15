import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/theme_controller.dart';
import '../features/auth/controllers/auth_controller.dart';
import 'router.dart';

/// Root widget: themes and the router. Providers are set up in main.dart (see di.dart).
class HandoffApp extends StatefulWidget {
  /// Creates the app. It reads the auth and theme controllers from the providers above it.
  const HandoffApp({super.key});

  @override
  State<HandoffApp> createState() => _HandoffAppState();
}

class _HandoffAppState extends State<HandoffApp> {
  late final GoRouter _router = createRouter(context.read<AuthController>());

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Handoff',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: context.watch<ThemeController>().mode,
      routerConfig: _router,
    );
  }
}
