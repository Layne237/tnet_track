#!/bin/bash
set -e

git clone https://github.com/flutter/flutter.git --depth 1 -b stable
export PATH="$PATH:$(pwd)/flutter/bin"

flutter --version
flutter config --enable-web
flutter pub get
flutter build web --release --dart-define=USE_FIREBASE=true
