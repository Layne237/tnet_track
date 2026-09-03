// Placeholder smoke test. The previous counter-app test no longer applies
// now that lib/main.dart boots TnetTrackApp behind Firebase.initializeApp().
//
// TODO: once Firebase test doubles are added (e.g. fake_cloud_firestore,
// firebase_auth_mocks), replace this with a real pump of TnetTrackApp
// wrapped in a ProviderScope with those doubles overriding the Firebase-
// backed providers.
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('placeholder', () {
    expect(true, isTrue);
  });
}
