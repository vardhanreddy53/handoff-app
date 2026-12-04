import 'package:flutter/material.dart';
import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';
import 'package:provider/provider.dart';

import 'app/app.dart';
import 'app/di.dart';
import 'app/firebase_setup.dart';
import 'app/maps_setup.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initFirebase();
  await initMaps();
  // On-device Gemma for listing drafts (FR-9). Only registers the engine;
  // the model downloads the first time someone lists an item.
  await FlutterEdgeAi.initialize(inferenceEngines: const [LiteRtLmEngine()]);
  runApp(MultiProvider(providers: buildProviders(), child: const HandoffApp()));
}
