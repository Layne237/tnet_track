// PLACEHOLDER — overwrite by running `flutterfire configure --project=tnet-track`
// from the repository root. It generates this exact file
// (lib/firebase_options.dart) with the real per-platform options.
//
// This stand-in exists only so the app compiles before that step. The mock
// backend (the default) never reads it; running with
// `--dart-define=USE_FIREBASE=true` while this placeholder is still here
// fails at startup with the message below.
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    throw UnsupportedError(
      'lib/firebase_options.dart is still the placeholder. '
      'Run `flutterfire configure --project=tnet-track` to generate it.',
    );
  }
}
