# Work plan

Built from `docs/takeover-audit.md` (numbers in brackets point to audit §4/§5).
P0 = breaks the app or leaks data, P1 = correctness, P2 = cleanup.
Executed top to bottom; the status column is updated as each task lands.

Tests use `flutter_test` only, with hand-written fakes and a fake Dio `HttpClientAdapter`, so no
mocking package is added.

## Phase 4: fixes

| ID | Pri | Task | Acceptance check | Status |
| --- | --- | --- | --- | --- |
| W1 | P0 | Make Android build on this machine: Gradle 9.3.1, AGP 9.1.0, google-services 4.4.3, Kotlin 2.4.0 [4.1] | `flutter build apk --debug` exits 0 | |
| W2 | P0 | `AuthInterceptor`: a 401 from a credential endpoint (login, google, register, verify-code, resend, forgot/reset password, `auth/me`) is passed through as an error; a 401 on any other request clears the stored session, then bounces to login [4.2, 4.10] | Tests: wrong-password login → `Left` with the server message and no bounce; protected 401 → bounce called once and token removed | |
| W3 | P0 | HTTP logging only in debug builds, and never logs the `Authorization` header [4.3] | Test: `ApiServices(logRequests: false)` installs no `PrettyDioLogger`; `grep requestHeader: true lib` is empty | |
| W4 | P0 | iOS `Info.plist`: add `NSPhotoLibraryUsageDescription`, `NSCameraUsageDescription` [4.4] | `plutil -lint` OK and both keys present | |
| W5 | P0 | Android release signing from an untracked `android/key.properties`; falls back to the debug key when it is absent [4.5] | `key.properties` and keystores are git-ignored; debug build still OK | |
| W6 | P1 | `return await` in the 5 try blocks [4.6] | analyzer shows 0 `unawaited_return_in_try_block`; test: a throwing parse inside login returns `Left` | |
| W7 | P1 | Every Cubit is safe against emit-after-close: `SafeEmit` overrides `emit`, and all cubits mix it in [4.7] | Test: closing a cubit mid-request does not throw; `grep -L SafeEmit` over cubit files is empty | |
| W8 | P1 | `TokenCubit`: only an `UnauthorizedFailure` ends the session; offline/5xx keeps it; no un-awaited async `fold` [4.8] | Tests for valid / unauthorized / network-failure / no-token | |
| W9 | P1 | `ErrorHandler` never throws on a non-JSON 5xx body; 401 maps to `UnauthorizedFailure` [4.9] | Tests: HTML 503 and 500 bodies, map body, 401 type | |
| W10 | P1 | Dispose `RobooAiScreen` controllers; register the background FCM handler once [4.11, 4.12] | Code review + analyze | |
| W11 | P2 | Delete the 35 unreachable files, dead helpers in `functions.dart`, legacy URLs [4.13, 4.14] | Reachability script reports 0 unreachable files | |
| W12 | P2 | Remove unused dependencies (`collection`, `cupertino_icons`, `date_format`, `flutter_svg`, `intl`, `version`, `phone_form_field`, `awesome_dialog`) [4.15] | Each has 0 imports; `pub get`, analyze, build OK | |
| W13 | P2 | One place for Dio timeouts; API host overridable with `--dart-define=API_HOST=...` (default unchanged) [4.16] | Test: `Urls.baseUrl` default is `https://api.robooq.com/api/` | |
| W14 | P2 | Lang parity: add `error`, `no_symptom` to `en.json` [4.17] | Parity script: identical key sets | |
| W15 | P2 | Replace the 3 deprecated API uses [4.18] | analyze 0 issues | |
| W16 | P2 | Stricter lints that the code then passes: `unawaited_futures`, `cancel_subscriptions`, `close_sinks`, `avoid_print`, `always_declare_return_types` | `flutter analyze` 0 issues with them on | |

## Phase 5: security (details in `docs/security-audit.md`)

| ID | Pri | Task | Acceptance check | Status |
| --- | --- | --- | --- | --- |
| S1 | P0 | Redact the 4 bearer tokens and 5 passwords from the Postman collection in the working tree; list what to rotate [5] | Secret scan of the tree finds 0 tokens/passwords | |
| S2 | P1 | Store the session token in the platform keychain/keystore (`flutter_secure_storage`), migrating an existing token once from SharedPreferences | Test: migration moves the token and deletes the prefs copy | |
| S3 | P1 | `android:allowBackup="false"` so app data is not copied into device backups | Manifest check | |
| S4 | P2 | Stop logging the FCM token; review remaining `log(...)` for personal data | grep | |
| S5 | P2 | `flutter pub outdated` / advisories review; document anything that is not fixed | Listed in the security audit | |

## Phase 6: shared widgets

Inventory and replacements are recorded in `docs/takeover-progress.md` as they land. First known
candidate: the two exit-app dialogs [4.19].

## Not planned (documented and left alone)

- Bundling the Cairo font instead of `GoogleFonts` runtime download [4.21]: this changes how
  first launch looks offline and adds about 1 MB. A product call.
- Rewriting the 718 `Colors.*` / 94 radius literals across all screens [4.20]: Phase 6 only
  tokenizes what it touches. A full sweep would change too much at once.
- Renaming `_iplm`/`_ipml` files, `Api_services`, `constats.dart`, `routs.dart`: churn with no
  behavior gain.
