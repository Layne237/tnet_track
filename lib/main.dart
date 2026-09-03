import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // TODO: run `flutterfire configure` to generate lib/firebase_options.dart,
  // then pass `options: DefaultFirebaseOptions.currentPlatform` here. Until
  // then this relies on platform-native config files (google-services.json /
  // GoogleService-Info.plist) being present.
  await Firebase.initializeApp();

  runApp(const ProviderScope(child: TnetTrackApp()));
}
