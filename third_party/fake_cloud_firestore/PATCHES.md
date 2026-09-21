# Local patch to fake_cloud_firestore 3.1.0

Vendored from pub.dev (`fake_cloud_firestore` 3.1.0, MIT — see LICENSE) and wired in via
`dependency_overrides` in the app's `pubspec.yaml`.

## Why

The app runs on an in-memory mock backend (`lib/core/mock/mock_backend.dart`) until a real
Firebase project is connected. Upstream's `MockFieldValueFactoryPlatform` mixes in
`MockPlatformInterfaceMixin`; `PlatformInterface.verify` throws
``MockPlatformInterfaceMixin is not intended for use in release builds`` whenever assertions are
disabled. Constructing `FakeFirebaseFirestore()` therefore threw in every release/profile build,
so `main()` died before `runApp()` and the deployed web app (Vercel) showed a blank page.

## The change

`lib/src/mock_field_value_factory_platform.dart`: `MockFieldValueFactoryPlatform` now
`extends FieldValueFactoryPlatform` instead of `with MockPlatformInterfaceMixin implements ...`.
Nothing else differs from upstream 3.1.0.

## Removing this

Drop the `dependency_overrides` entry and this folder once the app talks to a real Firebase
project (the mock backend is then unused) or upstream stops using the mixin.
