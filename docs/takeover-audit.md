# Takeover audit (Phase 1, read-only)

Date: 2026-12-15. Baseline commit: `56439c4`, tagged `pre-takeover`. All work after
this happens on branch `takeover`.

Every statement below was checked against the code or by running a command on this
machine. Claims I could not check are marked as such.

## 1. Stack and how to run it

| Item | Finding (verified) |
| --- | --- |
| App | Flutter mobile app "Roboo" (robotics-learning app for students), Android + iOS. No backend code in this repo. |
| Toolchain on this machine | Flutter 3.47.5 stable, Dart 3.13.4, at `/Users/ahn/develop/flutter/bin/flutter` (also the `flutter` on `PATH`). |
| SDK constraint | `pubspec.yaml`: `sdk: ^3.10.1`. |
| State management | `flutter_bloc` 9 Cubits (`presentation/view-model/`). No Riverpod/Provider. |
| DI | `get_it`, single file `lib/core/utils/services_locater.dart`, global `getit`. |
| Routing | `MaterialApp(routes:)` named routes in `lib/core/utils/routs.dart` plus a global `navigatorKey` in `constats.dart`; some screens push `MaterialPageRoute` directly (7 files). |
| Data layer | `Dio` wrapped by `lib/core/Api_services/api_services.dart` → feature repos returning `Either<Failure, T>` (`dartz`) → Cubits. Hand-written `fromJson`, no codegen. |
| Backend | `https://api.robooq.com/api/` (Laravel/Sanctum, per the Postman collection). |
| Local storage | `shared_preferences` via `CacheHelper` (token, user JSON, locale, FCM token, device id). |
| Push | Firebase Messaging + flutter_local_notifications. |
| Localization | Custom JSON loader `AppLocalizations`, `"key".tr(context)`, `assets/lang/{en,ar}.json`. |
| Theme | `AppColors` (`colors.dart`), `Styles` (`styles.dart`), `GoogleFonts.cairo` fetched at runtime. |
| Tests | **None.** No `test/` directory. |
| CI | None. |

### Commands (each one run on 2026-12-15)

| Command | Result |
| --- | --- |
| `flutter pub get` | OK. |
| `flutter analyze` | **0 errors, 5 warnings, 3 infos** (see 2). |
| `dart format --output=none --set-exit-if-changed lib` | OK, 0 files would change. |
| `flutter test` | Fails: `Test directory "test" not found.` |
| `flutter build apk --debug` | **FAILS**: "Java 25.0.3 is incompatible with Gradle 8.14". The only JDK on this machine is Android Studio's bundled JBR 25; `/usr/libexec/java_home` finds none. |

## 2. Baseline numbers

- Analyzer: 0 errors, 5 warnings, 3 infos.
  - 5 × `unawaited_return_in_try_block`: `profile_repo_impl.dart:51,94,137` and
    `login_repo_ipml.dart:38,59`. **These are real bugs**: an exception thrown while
    building the session (parse error, cache write) escapes the `try/catch` and reaches
    the Cubit as an unhandled async error.
  - 3 × `deprecated_member_use`: `robot_message_bubble.dart:143,144` (`translate`,
    `scale`), `courses_filter_tabs_widget.dart:85` (`cacheExtent`).
- Tests: 0 (no test dir).
- Build: Android debug build fails (toolchain, see above). iOS not built (needs signing; not attempted).

## 3. Structure (verified)

```
lib/
  main.dart                 app bootstrap, MaterialApp, exit dialog
  firebase_options.dart     flutterfire generated
  core/
    Api_services/           ApiServices (Dio wrapper), AuthInterceptor, Urls
    errors/                 Failure types (failuer.dart), ErrorHandler
    locale/  navigation/    LocaleCubit, MainNavCubit
    models/                 PaginationModel (+ dead page_info.dart)
    notification_services/  FirebaseApi, FcmTokenSync
    utils/                  DI, routes, CacheHelper, colors, styles, helpers
    widgets/                34 shared widgets (6 of them dead, see 5)
  features/
    app/<feature>/          cart, course, courses, favorites, games, home, leaderboard,
                            my-courses, my-school, news, notifications, orders,
                            product-details, profile, quizes, roboo-ai, store
    auth/                   login, register, forget-password, token, logout
    shared/                 complaints, faq, on-boarding, privacy_policy, settings,
                            splash, topics
    temp/                   template feature, nothing imports it
```

Feature shape: `data/{models,repos}` + `presentation/{view,view-model}`. Repo contract
`x_repo.dart` + implementation `x_repo_impl.dart` (older auth files use `_iplm`/`_ipml`).
Cubits are created at the screen with `BlocProvider(create: ...)`; app-wide cubits are
`get_it` lazy singletons (`CartCubit`, `FavoritesCubit`, `CourseFavoritesCubit`,
`NotificationsBadgeCubit`, `LocaleCubit`, `MainNavCubit`), `OrdersCubit` is a factory.

Layering holds: no file under `presentation/` imports `ApiServices` or `Dio`, or parses JSON.
`core` depends on features in a few places (`api_services.dart` imports `LoginScreen`;
`constats.dart`/`app_settings_holder.dart` import the settings feature; DI and routes import all).

## 4. Problems found in the code

### P0: breaks the app or leaks data
1. **Build broken on this machine**: Gradle 8.14 cannot run on the only installed JDK (25).
2. **Wrong-password login is treated as an expired session.** The API answers wrong
   credentials with 401 (Postman "99. Error Cases"). `AuthInterceptor` handles every 401 by
   pushing `LoginScreen` with `pushNamedAndRemoveUntil` and resolving a fake
   `{'message':'Unauthorized'}` response. The login screen is rebuilt (input lost), the
   user sees the untranslated key `Unauthorized`, and the old `LoginCubit` emits after
   `close` (StateError). Same for `auth/google`, `verify-code`, `reset-password`.
3. **Request logging in release builds**: `PrettyDioLogger` is always on, with
   `requestHeader: true` and `requestBody: true`. That prints the Bearer token, passwords and
   OTP codes to the device log (logcat / Console) in production.
4. **iOS: missing `NSPhotoLibraryUsageDescription` / `NSCameraUsageDescription`** in
   `Info.plist`, while `image_picker` is used (profile photo, homework upload). This
   causes an App Store rejection (ITMS-90683) and can crash on older iOS.
5. **Android release is signed with the debug key** (`build.gradle.kts`
   `signingConfig = debug`). This cannot be uploaded to Play.

### P1: correctness
6. `unawaited_return_in_try_block` × 5 (see 2): errors escape `try/catch`.
7. **Emit after close**: 16 Cubits emit after an `await` without the `SafeEmit`
   guard the repo already has (login, register, reset password, token, logout, profile,
   profile password, favorites, cart, leaderboard, product details, legal content,
   feedback, topics, locale; orders partially). Leaving a screen mid-request throws
   `StateError: Cannot emit new states after calling close`.
8. **`TokenCubit` logs the user out on any failure**: offline start, a timeout or a 500 from
   `auth/me` deletes the stored token. Its `fold` callback is also `async` and is never
   awaited.
9. `ErrorHandler` 503 branch does `response.data['message']` on a possibly-String
   body outside any `try`. An HTML 503 page makes the error handler itself throw.
10. A 401 on an authenticated request never clears the stored token, so the dead token is
   sent again on every later request until logout.
11. `RobooAiScreen` never disposes its `TextEditingController` and `ScrollController`.
12. `FirebaseMessaging.onBackgroundMessage` is registered twice (`main.dart` and
   `FirebaseApi.initPushNotifications`).

### P2: cleanup
13. **35 Dart files unreachable from `main.dart`**: all 21 `temp_*` files (including
   `lib/features/temp/`), `core/models/page_info.dart`, `core/utils/v_banner_painter.dart`,
   `core/widgets/{custom_error_widget,responsive_text,secondry_button,shimmer_container}.dart`,
   `course/.../video_header_widget.dart`, `games/.../{game_list_item_widget,games_icon_widget}.dart`,
   `auth/data/models/user_model.dart`, `auth/.../{custom_otp_field,custom_phone_field}.dart`,
   `shared/topics/.../topics_cubit/*`.
14. Dead helpers in `functions.dart`: `showCustomDialog`, `showAwesomeDialog`,
   `toggleScreenshot`, `goRoute`, `resetHomeCubits`. Dead legacy URLs in `urls.dart`
   (`login`, `getProfile`, `assetsBaseUrl`, ...). They reference 4 localization keys
   (`cancel`, `yes`, `no`, `try_again`) that exist in neither language file.
15. **Unused dependencies**: `collection`, `cupertino_icons`, `date_format`, `flutter_svg`,
   `intl`, `version` (0 imports); `phone_form_field` and `awesome_dialog` are used only by
   dead code.
16. Dio timeouts are configured twice (1 min in DI, 15/30/30 s in `ApiServices`; the latter wins).
17. `ar.json` has 2 keys `en.json` lacks (`error`, `no_symptom`).
18. Deprecated API uses × 3 (see 2).
19. Two different exit-app dialogs: a styled one in `main.dart` and a plain `AlertDialog`
   in `main_screen.dart`.
20. Style literals: 718 `Colors.*` uses, 18 raw `Color(0x...)` outside `colors.dart`,
   94 `BorderRadius.circular(<n>)`, 133 direct `GoogleFonts.*` calls. Theme tokens are thin.
21. `GoogleFonts` downloads Cairo at runtime (an offline first launch falls back to the
   system font). Kept for now; see the work plan.

## 5. Security observations (input to Phase 5)

- **Secrets in the repo:** `Roboo — Professional App API.postman_collection.json` contains
  **4 Sanctum bearer tokens** in example responses and **5 distinct account passwords** in
  example requests (accounts on `robooq.com` / `example.com`). They are in git history.
  Values were not printed.
- Firebase API keys (`firebase_options.dart`, `google-services.json`, `GoogleService-Info.plist`)
  and the Google OAuth client id are public client identifiers, not secrets. They should be
  restricted in Google Cloud Console.
- No `.env`, keystore, `key.properties` or service-account file was ever committed (history scanned).
- Token stored in plain `SharedPreferences`; Android `allowBackup` defaults to true, so it
  is included in device backups.
- All endpoints are HTTPS; no custom certificate handling; no cleartext traffic.
- FCM token written to the debug log (`notification.dart`, `developer.log`; release no-op).

## 6. AI-instruction files: claim check

Files found: `AGENTS.md`, `.ai/{architecture,code-style,api-integration,feature-api-mapping,skills,todo}.md`
(~230 KB), `.claude/skills/api-feature-integration/{SKILL.md,references/patterns.md}`,
`add_feature_prompt.txt`, `FEATURE-QUIZ-HOMEWORK-COURSES.md` (a **backend** repo doc: it
references `app/Services/QuizService.php` and `php artisan test`), `UPDATE_PROFILE_API_DOCUMENTATION.md`.
No `CLAUDE.md`, `.codex/`, `.cursor/` or `rules/` exist.

Every file path referenced in these docs was checked automatically. All exist except
`ORDERS_AND_CART_API_DOCUMENTATION.md` (deleted, per the docs themselves),
`CHANGES-FOR-FLUTTER-2026-08-30.md` and `docs/PHASE-1-INVARIANTS.md` (never in this repo).

| # | Claim (file) | Verdict | Evidence |
| --- | --- | --- | --- |
| 1 | MVVM `View -> Cubit -> Repository -> ApiServices`, Cubit is the ViewModel (AGENTS, architecture) | TRUE | No presentation file imports `ApiServices`/Dio. |
| 2 | Repos return `Either<Failure,T>`, use `ErrorHandler` (all) | TRUE | 63 files import `dartz`. |
| 3 | Integrated features use sealed state + `StatusDisplayWidget` (AGENTS) | TRUE (mostly) | 25 files use `StatusDisplayWidget`. |
| 4 | "`my-courses` not integrated (blocked, no endpoint)" (AGENTS, mapping table) | WRONG | `MyCoursesRepoImpl` calls `my/courses`; screen uses `MyCoursesCubit`. AGENTS itself says `my/courses` "works and is used". |
| 5 | "Features that still contain `temp_*` are the unintegrated ones" (AGENTS) | WRONG | `profile` (integrated) has `temp_*`; no `temp_*` file is imported anywhere. |
| 6 | `shared/topics` cubit "reused by courses + quizes" (mapping) | WRONG | `TopicsCubit` is imported by nothing; courses/quizzes use `TopicsRepo` from their own cubits. |
| 7 | Home "My Courses card is still mock" (mapping) | OUTDATED | `HomeCubit` takes `MyCoursesRepo`. |
| 8 | "most app features have placeholder temp_repo", "get_it registers only a small subset", "most screens render hardcoded data" (architecture) | OUTDATED | 30+ repos registered; screens wired. |
| 9 | "no `test/` directory" (architecture) | TRUE | — |
| 10 | Only `CartCubit`, `FavoritesCubit` lazy singletons, `OrdersCubit` factory (SKILL) | OUTDATED | Also `CourseFavoritesCubit`, `NotificationsBadgeCubit`, `LocaleCubit`, `MainNavCubit`. |
| 11 | `ApiServices.get` takes only `endPoint`; build query with `Uri(...)` as `_coursesEndpointWithFilters` does (SKILL) | TRUE | `courses_repo_impl.dart:176`. |
| 12 | `Urls.baseUrl` must stay https; base URL set once in `ApiServices` ctor (SKILL) | TRUE | `api_services.dart`. |
| 13 | 401 → `AuthInterceptor` bounces to login; 403 never logs out (SKILL) | TRUE, but the 401 handling is a bug (see 4.2). | |
| 14 | Error messages are translation keys; every `ErrorHandler` constant is in both lang files (SKILL) | TRUE | Script check: all present. |
| 15 | flutter path `/Users/ahn/develop/flutter/bin/flutter` (SKILL) | TRUE | — |
| 16 | Images go through `ApiMediaUrlResolver.resolve` (SKILL) | TRUE | `core/utils/api_media_url_resolver.dart`. |
| 17 | Three pagination shapes (SKILL) | UNVERIFIABLE here (live API); consistent with the repos. | |
| 18 | Postman is the source of truth, but the live API wins (AGENTS) | UNVERIFIABLE offline; reasonable policy. | |
| 19 | Naming `_repo_impl`, `presentation/view-model/` (code-style) | TRUE for new code; legacy `_iplm/_ipml` remain. | |
| 20 | Settings/notifications features (not mentioned anywhere in AGENTS) | MISSING | `shared/settings`, `app/notifications` exist and are wired. |
| 21 | `.ai/todo.md`, `.ai/api-integration.md`, per-section `Current status` lines in mapping | OUTDATED / historical | Dated change logs (Aug 2026); the mapping table says it overrides them. |
| 22 | `add_feature_prompt.txt` | OUTDATED | A prompt template that points to the same docs. |

Invented or nonexistent items: the 3 missing docs above. No invented commands or libraries
were found. Every package the docs name is in `pubspec.yaml`.
