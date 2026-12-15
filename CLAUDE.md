# Roboo (Flutter app)

Student app for a robotics-learning platform: courses and lessons, quizzes, school
homework, a store with cart/orders/favorites, news, leaderboard, notifications.
Android + iOS. English and Arabic (RTL). The backend (Laravel + Sanctum) lives in a
separate repo; this repo is only the mobile client.

## Commands (verified on Flutter 3.47.5 / Dart 3.13.4)

```bash
flutter pub get
flutter analyze                                   # never add issues
dart format --output=none --set-exit-if-changed lib
flutter run                                       # needs a device/emulator
```

There is no `test/` directory yet, so `flutter test` has nothing to run.

Build gotchas:
- `flutter build apk` currently fails on a machine whose only JDK is 25 (Android Studio's
  bundled JBR): Gradle 8.14 does not support Java 25. Tracked in `docs/takeover-audit.md` §4.
- A base-URL change needs a hot **restart**: `ApiServices` sets `baseUrl` once in its constructor.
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
    utils/cache_helper.dart      SharedPreferences wrapper (token, user, locale)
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
`games` and `roboo-ai` are UI only, with no backend; do not invent endpoints for them.

## Conventions the code follows

- **Repos** return `Future<Either<Failure, T>>` (dartz). Check `response.data['success'] == true`,
  parse defensively, `catch (e) { return left(ErrorHandler.handle(e)); }`. Use
  `return await` inside `try`, never a bare `return future`.
- **Endpoints** are `static const` (or an `int id` helper) in `core/Api_services/urls.dart`.
  `ApiServices.get` has no query map: build query strings with `Uri(path:, queryParameters:)`.
- **Models** are hand-written `fromJson` with nullable fields (no codegen). Image URLs go
  through `ApiMediaUrlResolver.resolve`. Localized fields are exposed as `titleFor(languageCode)`.
- **Cubits** use a `sealed` state (Initial/Loading/Loaded/Empty/Error). Mix in
  `SafeEmit<State>` and emit through `safeEmit` after any `await` (newer cubits do; older
  auth/cart/profile cubits still call `emit` directly). Screen-scoped cubits
  are created with `BlocProvider(create: (_) => XCubit(getit.get())..load())`. App-wide
  cubits (cart, favorites, course favorites, notification badge, locale, main nav) are
  `get_it` lazy singletons and are provided with `BlocProvider.value`.
- **Screens** render loading/empty/error through `StatusDisplayWidget`. No `Dio`,
  `ApiServices` or JSON parsing under `presentation/`.
- **Strings**: every visible string is a key, used as `'key'.tr(context)`, present in **both**
  `assets/lang/en.json` and `assets/lang/ar.json`. `Failure.message` is a translation key
  (or a backend message key such as `auth.code_expired`), rendered with `.tr(context)`.
- **DI**: every new repo is registered in `services_locater.dart`. Widgets never construct repos.
- **Errors**: 401 = session problem (interceptor). 403 = authenticated but not allowed;
  never log the user out for it.

## Boundaries

Always:
- Run `flutter analyze` (and `flutter test` once tests exist) before committing; do not add issues.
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
- `docs/takeover-audit.md` (verified audit), `docs/decisions.md` (decision log),
  `docs/takeover-progress.md` (takeover status).
- `docs/archive/`: historical notes from earlier agents; do not treat them as current.
