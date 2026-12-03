import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app/app.dart';
import 'app/di.dart';
import 'app/firebase_setup.dart';
import 'app/maps_setup.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initFirebase();
  await initMaps();
  runApp(MultiProvider(providers: buildProviders(), child: const HandoffApp()));
}
