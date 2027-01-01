# Roboo (Flutter app)

Student app for a robotics-learning platform: courses and lessons, quizzes, school
homework, a store with cart/orders/favorites, news, leaderboard, notifications.
Android + iOS. English and Arabic (RTL). The backend (Laravel + Sanctum) lives in a
separate repo; this repo is only the mobile client.

## Commands (verified on Flutter 3.47.5 / Dart 3.13.4)

```bash
flutter pub get
flutter analyze                                   # must stay at 0 issues
dart format --output=none --set-exit-if-changed lib test
flutter test                                      # unit tests under test/
flutter build apk --debug
flutter run                                       # needs a device/emulator
flutter run --dart-define=API_HOST=<host>         # point at another backend (HTTPS)
```

Build gotchas:
- Android toolchain: Gradle 9.3.1, AGP 9.1.0, JDK 25 (Android Studio's JBR) works.
  `android/gradle.properties` keeps the Flutter migrator's `android.newDsl=false` and
  `android.builtInKotlin=false`; the app module applies no Kotlin plugin itself. Release signing reads the untracked `android/key.properties`; without it the
  release build is signed with the debug key and cannot go to Play.
- A base-URL change needs a hot **restart**: `ApiServices` sets `baseUrl` once in its constructor.
- App icon: edit `design/app_icon/*.svg`, export the PNGs, run `dart run flutter_launcher_icons`.
  A new `GoogleFonts` weight needs its `.ttf` in `assets/google_fonts/`.
- iOS builds need Xcode signing set up locally; they are not verified here.

## Architecture

`View → Cubit → Repository → ApiServices (Dio)`. Cubit **is** the ViewModel; there is no
other state-management library and no separate ViewModel class.

```
lib/
  main.dart                      bootstrap: CacheHelper, DI, Firebase, MaterialApp
  core/
    Api_services/                ApiServices (Dio wrapper, headers, timeouts),
                                 AuthInterceptor (401 handling), Urls (endpoint consts)
    errors/                      Failure subclasses (failuer.dart) + ErrorHandler
    utils/services_locater.dart  get_it registrations (global `getit`)
    utils/routs.dart             named routes map (Routes.routes)
    session/                     SessionStore (token + cached user + isGuest); token in
                                 flutter_secure_storage via MigratingTokenVault
    utils/cache_helper.dart      SharedPreferences wrapper (user, locale, FCM token, ...)
    utils/safe_emit.dart         SafeEmit mixin for Cubits
    utils/colors.dart, styles.dart   AppColors / Styles tokens
    widgets/                     shared widgets (StatusDisplayWidget, PrimaryButton, ...)
  features/
    app/<feature>/               logged-in app features
    auth/                        login, register, OTP verify, forgot password, token check
    shared/                      faq, complaints, privacy/terms, settings, splash, onboarding, topics
```

Feature layout: `data/models/`, `data/repos/<x>_repo.dart` (abstract) +
`<x>_repo_impl.dart`, `presentation/view/` (screens + `widgets/`),
`presentation/view-model/<x>_cubit/<x>_cubit.dart` + `<x>_state.dart` (`part of`).
Older auth repos are named `_iplm` / `_ipml`; leave those names unless you are renaming
them on purpose.

Integration status per feature, endpoints and API quirks: `docs/api/feature-api-mapping.md`.
`games` is UI only, with no backend; do not invent endpoints for it.

## Conventions the code follows

- **Repos** return `Future<Either<Failure, T>>` (dartz). Check `response.data['success'] == true`,
  parse defensively, `catch (e) { return left(ErrorHandler.handle(e)); }`. Use
  `return await` inside `try`, never a bare `return future`.
- **Endpoints** are `static const` (or an `int id` helper) in `core/Api_services/urls.dart`.
  `ApiServices.get` has no query map: build query strings with `Uri(path:, queryParameters:)`.
- **Models** are hand-written `fromJson` with nullable fields (no codegen). New image URL
  fields go through `ApiMediaUrlResolver.resolve` (a few older user/profile models still
  read them raw). Localized fields are exposed as `titleFor(languageCode)`.
- **Cubits** use a `sealed` state (Initial/Loading/Loaded/Empty/Error) and every cubit mixes
  in `SafeEmit<State>`, which turns an `emit` after `close` into a no-op. Keep it on new cubits. Screen-scoped cubits
  are created with `BlocProvider(create: (_) => XCubit(getit.get())..load())`. App-wide
  cubits (cart, favorites, course favorites, notification badge, locale, main nav) are
  `get_it` lazy singletons and are provided with `BlocProvider.value`.
- **Screens** render loading/empty/error through `StatusDisplayWidget`. No `Dio`,
  `ApiServices` or JSON parsing under `presentation/`.
- **Shared UI** in `core/`: `LoadMoreIndicator` (pagination spinner), `PrimaryButtonLoading`,
  `showExitAppDialog`, `CodeEntryDialog`, `SkewedIcon`, `showErrorMessage` /
  `showSuccessMessage` for snackbars, and the `ResendCountdown` State mixin for OTP screens.
  Store screens wrap themselves in `StoreActionFeedback` (cart/favorite snackbars). Reuse
  them; don't copy them into a feature.
- **Strings**: every visible string is a key, used as `'key'.tr(context)`, present in **both**
  `assets/lang/en.json` and `assets/lang/ar.json`. `Failure.message` is a translation key
  (or a backend message key such as `auth.code_expired`), rendered with `.tr(context)`.
- **Requests**: start them in a cubit's `create` or in `initState`, never in `build`. Tabs of
  `MainScreen` are built on first open. Reuse `TopicsRepo.getTopics()`; it is cached.
- **Network images**: `CachedImage` or `CustomImageWidget` only, never `CachedNetworkImage` or `Image.network`
  (a test checks). They keep the picture on the phone and limit how large it is decoded.
- **Video**: `AppVideoPlayer` plays everything (HLS and MP4). Read `docs/video-player.md` before
  changing it, `ImpellerBackend` in the manifest, or the texture flag in `MainActivity.kt`.
- **Saved lessons** (`features/app/saved-lessons/`, `core/video/`): encrypted files per account, hidden
  on lessons without `download_options`. Same doc; backend contract in
  `docs/mobile-api-update-2027-01.md`. Never log, store or show the download `url`.
- **No screen capture**: pages that show lesson video or quiz questions (result included) are wrapped in
  `SecureScreen`.
- **Prices**: show them with `formatPrice(context, amount)`; models keep the raw amount.
- **DI**: every new repo is registered in `services_locater.dart`. Widgets never construct repos.
- **Session**: sign-in paths call `SessionStore.save`, sign-out paths call `SessionStore.clear`;
  never write the token or `isGuest` directly. A new app-wide cubit holding one user's data must be
  added to `resetUserScopedState` in `services_locater.dart`.
- **Errors**: 401 becomes `UnauthorizedFailure`. On credential endpoints (login, register,
  OTP, password reset) it is shown to the user; on `auth/me` (startup token check)
  `TokenCubit` clears the session quietly; on any other request
  `AuthInterceptor` clears the session and bounces to login. 403 = authenticated but not
  allowed; never log the user out for it.
- **Tests** live in `test/` mirroring `lib/`. Use hand-written fakes that `implements` the
  real interface (`test/helpers/`), and `FakeHttpAdapter` to run real `ApiServices` without network.

## Boundaries

Always:
- Run `flutter analyze` and `flutter test` before committing; keep analyze at 0 issues.
- Add a test with every bug fix.
- Add both `en` and `ar` translations for new strings.
- Keep behavior and visuals unchanged unless fixing a bug; log non-obvious choices in
  `docs/decisions.md`.

Ask first:
- Adding a dependency, or changing `android/` / `ios/` build configuration.
- Changing auth/session handling, token storage, or `Urls.baseUrl`.
- Any change that needs a backend change.

Never:
- Commit secrets, keystores, `key.properties`, or real tokens/passwords (including in
  Postman examples).
- Call admin or teacher endpoints from student features.
- Deploy, publish to stores, or touch the production database.
- Rewrite git history.

## Deeper docs

- `docs/api/feature-api-mapping.md`: feature → endpoint map, status table, API quirks.
- `docs/api/endpoint-digest.md`: request/response digest of the Postman collection.
- `docs/api/Roboo — Professional App API.postman_collection.json`: API contract (the live API wins
  where an example is stale).
- `.claude/skills/api-feature-integration/`: step-by-step skill + code templates for wiring a feature.
- `docs/takeover-audit.md` (verified audit), `docs/work-plan.md`, `docs/decisions.md`
  (decision log), `docs/takeover-progress.md` (takeover status).
- `docs/archive/`: historical notes from earlier agents; do not treat them as current.
