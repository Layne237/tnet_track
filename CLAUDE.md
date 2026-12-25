# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project state

**TNET TRACK** is a Flutter mobile app: a Training & Alumni Management System for **THE NET**, a
digital skills training center in Douala, Cameroon. All 32 screens are built (no route points to a
stub any more) and run end-to-end against the mock backend; the same app also runs on real
Firebase behind a switch (see Commands); remaining work is security rules, the open
`TODO: real Firebase` / `TODO: when real Firebase` items, and translating the remaining
English-only screens (see Localisation below).

### Roles

Six user roles, each with its own dashboard/flow:
- **Super Admin** — institution-wide analytics, trainer/staff management, training-programs management.
- **Staff / Coordinator** — reviews applications, assigns students to cohorts, posts announcements.
- **Trainer** — manages assigned cohorts: roster, attendance marking, materials upload, grading.
- **Student / Trainee** — views their cohort/module/curriculum timeline, attendance, materials,
  announcements, and certificate.
- **Prospective Student (public, no login)** — browses trainings and submits applications.
- **Alumni** — a post-graduation student state (see `EnrollmentStatus.alumni`); shares the student
  flow/home.

### Screen flows (32 screens total)

| Flow | Count | Route prefix |
|---|---|---|
| Auth | 5 | `/login`, `/signup`, `/onboarding`, `/splash`, `/role-redirect` |
| Public | 4 | `/` (browse), `/programs/:trainingId`, `/programs/:trainingId/apply`, `/apply/confirmation/:code` |
| Student | 6 | `/student/*` |
| Trainer | 5 | `/trainer/*` |
| Staff | 5 | `/staff/*` |
| Admin | 5 | `/admin/*` |
| Shared/cross-cutting | 2 | `/notifications`, `/settings` |

Route names/paths are centralized in `AppRoutes` ([lib/core/routing/app_router.dart](lib/core/routing/app_router.dart)).

### Design reference

- [design/README.md](design/README.md) explains what goes in `design/` — exported Claude Design
  HTML/PDF screens, to be treated as the source of truth for layout/copy/flow once added.
- Until a design export exists for a given screen, build from the design-system values below plus
  the shared widgets in `lib/shared/widgets/`.

The UI is bilingual (English / Français) — see the Settings screen and `Language` in the design
prototype vocabulary.

## Commands

Standard Flutter CLI workflow (run from the repository root):

```
flutter pub get                    # install/sync dependencies (run after editing pubspec.yaml)
flutter run                        # run the app on a connected device/emulator or Chrome
flutter run -d windows             # run natively on Windows (this dev machine)
flutter run -d chrome              # run in a browser
flutter test                       # run all tests
flutter test test/widget_test.dart # run a single test file
flutter analyze                    # static analysis / lint check (uses analysis_options.yaml)
flutter build windows              # produce a release Windows build
flutter build apk / build ios / build web   # platform release builds
```

No custom build/lint/test tooling beyond the standard Flutter SDK commands — `analysis_options.yaml`
just includes the stock `flutter_lints` rule set with no overrides.

**Backend switch: mock by default, real Firebase on request.** One compile-time flag,
`kUseFirebase` (`bool.fromEnvironment('USE_FIREBASE')`, default `false`) in
[lib/core/config/backend_config.dart](lib/core/config/backend_config.dart), picks the backend.
`AppBackend.auth` / `.firestore` are the only place that chooses between the real
SDK and `MockBackend` ([lib/core/mock/mock_backend.dart](lib/core/mock/mock_backend.dart), a
`fake_cloud_firestore` + `firebase_auth_mocks` in-memory stand-in); `FirestoreService`,
`FirebaseAuthService`, `AuthService` and account provisioning fall back to them when no instance is
injected. `StorageService` posts material bytes to Cloudinary in Firebase mode and returns a
`mock://storage/...` URL without network calls in mock mode. `main()` calls `AppBackend.init()`:
- **Mock (default — `flutter run`, `flutter test`):** Firebase is never
  initialised; the mock is seeded with demo data. Demo login: `student@thenet.cm` /
  `password123`; signing up fresh starts a new, unenrolled student.
- **Firebase (`--dart-define=USE_FIREBASE=true`, used by `vercel-build.sh` for production web):**
  `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)` against project
  `tnet-track`; no seeding, no demo accounts. `lib/firebase_options.dart` has the real web
  options from `flutterfire configure --project=tnet-track` (other platforms still throw
  `UnsupportedError` until configured).
  Trainer/staff accounts are created on a secondary `FirebaseApp` named `provisioning`, so the
  admin stays signed in. Certificate numbers come from a transaction on `counters/{year}`.
  Composite indexes live in `firestore.indexes.json` (`firebase deploy --only firestore:indexes`).

## Architecture

- **State management**: Riverpod (`flutter_riverpod`). Providers live in `lib/providers/`, one file
  per role (`auth_provider.dart`, `student_provider.dart`, `trainer_provider.dart`,
  `staff_provider.dart`, `admin_provider.dart`). Each repository provider (e.g.
  `cohortRepositoryProvider`, `trainingRepositoryProvider`) is declared exactly **once**, in whichever
  provider file "owns" that data primarily, and imported from the others — don't redeclare a
  repository provider in a second file.
- **Routing**: `go_router`, configured in `lib/core/routing/app_router.dart` via `routerProvider`
  (a Riverpod `Provider<GoRouter>`). Role-based redirect logic lives in the router's `redirect`
  callback: it resolves the signed-in user's role from Firestore (`getUserRole`) and sends them to
  `AppRoutes.homeRouteFor(role)`. Unauthenticated users are confined to public/auth routes;
  `/student`, `/trainer`, `/staff`, `/admin` prefixes require sign-in.
- **Backend**: Firebase Auth + Cloud Firestore; material files use Cloudinary's unsigned upload API
  (`CLOUDINARY_CLOUD_NAME` defaults to `eysgijh2`, `CLOUDINARY_UPLOAD_PRESET` to `ml_default`) because
  the project stays on the Spark plan with no Firebase Storage bucket.
  `lib/data/services/firestore_service.dart` is a generic `FirestoreService<T>` CRUD/query wrapper
  that each repository in `lib/data/repositories/` instantiates with its model's
  `fromFirestore`/`toFirestore`. Collection names are centralized in
  `AppConstants` ([lib/core/constants/app_constants.dart](lib/core/constants/app_constants.dart)).
  There's no separate `UserModel` — role is stored directly on a `users/{uid}` document
  (`{email, fullName, phone, role}`) and read via `AuthService.getUserRole`.
- **Data models** (`lib/data/models/`): `StudentModel`, `TrainerModel`, `CohortModel` (a scheduled run
  of a track), `TrainingModel` (the track/program itself, with embedded `TrainingModuleItem`
  curriculum entries), `AttendanceModel`, `CertificateModel`, `ApplicationModel` (prospective-student
  applications, pre-account). `StudentModel.enrolledTracks` is a list of training ids, supporting a
  student who has been enrolled in more than one track over time.
- **Feature folders** (`lib/features/<flow>/`): each has `screens/` and `widgets/`; `auth/` also has
  `auth_service.dart` (app-level auth orchestration wrapping `FirebaseAuthService` + role lookup —
  distinct from the low-level `lib/data/services/firebase_auth_service.dart`).
- **Design system** (`lib/core/theme/`): `AppColors` (primary `#0EA5E9`, secondary `#1F2937`,
  background `#F9FAFB`, surface `#FFFFFF`, success/warning/error), `AppTextStyles` (Inter via
  `google_fonts`, bold headings, generous line height), and in `app_theme.dart`: `AppRadius`
  (12–16px scale, `.card`/`.button` = 14), `AppShadows.card` (the only elevated surface — everything
  else is flat), and `AppSpacing`. `AppTheme.light` wires all of this into one `ThemeData`; there is
  no dark theme yet.
- **Shared widgets** (`lib/shared/widgets/`): `PrimaryButton`/`SecondaryButton` (loading-state aware),
  `StatusBadge` (takes an `AppStatus` enum: success/pending/error/neutral), `AppProgressBar` /
  `AppProgressRing` (linear and ring progress, e.g. course completion vs. dashboard KPIs),
  `EmptyState` (icon + message + optional action — used as the placeholder body for every unbuilt
  screen), `AppCard` (the base shadowed surface). Build new screens out of these rather than
  one-off `Container`/`ElevatedButton` styling.
- **Localisation** (English/French): standard `gen-l10n` — edit `lib/l10n/app_en.arb` (template) and
  `app_fr.arb`, then `flutter gen-l10n` (also runs on `flutter pub get`); generated
  `lib/l10n/app_localizations*.dart` are committed. Read strings with `context.l10n`
  (`lib/l10n/l10n.dart`, falls back to English when no delegate is present, e.g. in bare test apps).
  `localeProvider` persists the Settings choice; with none, the device language is used if en/fr.
  Translated so far: Settings, Notifications (incl. generated notification texts), Login. Every
  other screen is still English-only.
- Platform scaffolding exists for android, ios, linux, macos, web, and windows (all generated by
  `flutter create` and largely untouched) — the app is multi-platform by default.
