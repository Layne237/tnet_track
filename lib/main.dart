import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/config/backend_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Mock backend by default (seeded with demo data); real Firebase with
  // `--dart-define=USE_FIREBASE=true` — see core/config/backend_config.dart.
  await AppBackend.init();

  runApp(const ProviderScope(child: TnetTrackApp()));
}
