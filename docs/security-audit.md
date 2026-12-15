# Security audit (Phase 5)

Date: 2026-12-15, branch `takeover`. Scope: this Flutter client and its repo, including git
history. The Laravel backend is a separate repo and was not reviewed; backend items below
are recommendations, not findings. No Supabase or other BaaS is used, so there are no RLS
rules to check.

## Things you must do by hand

| # | Urgency | What | Exact steps |
| --- | --- | --- | --- |
| H1 | **Now** | **Revoke the 4 Sanctum bearer tokens** that were committed in `Roboo — Professional App API.postman_collection.json` (example responses). They are redacted in the current tree but remain in git history (2 commits touch the file). | On the backend (production *and* any staging DB the export came from), delete the matching rows from `personal_access_tokens`. Simplest: `php artisan tinker` → `\Laravel\Sanctum\PersonalAccessToken::query()->delete();` signs every user out once. Narrower: delete tokens for the demo accounts used in the collection, or tokens created before 2026-08-29. |
| H2 | **Now** | **Change the passwords** of the accounts whose passwords appear in the collection's example requests (5 distinct values, accounts on `robooq.com` / `example.com`). | Reset each demo/test account password in the admin dashboard or DB. If any of these is a real person's password, ask them to change it everywhere they reused it. |
| H3 | Before the repo is shared further | Git history still holds H1/H2. History was **not** rewritten (per the takeover rules). | If the repo is or will be public/shared: after H1+H2, optionally purge with `git filter-repo --path "Roboo — Professional App API.postman_collection.json" --invert-paths` on a fresh clone and force-push, coordinated with everyone who has a clone. After H1+H2 the leaked values are dead, so this is hygiene, not urgency. |
| H4 | Before release | **Create an upload keystore** for Play. Release builds currently fall back to the debug key. | `keytool -genkey -v -keystore ~/roboo-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`, then create `android/key.properties` (git-ignored) with `storeFile=/abs/path/roboo-upload.jks`, `storePassword=…`, `keyAlias=upload`, `keyPassword=…`. Back up the keystore and passwords outside the repo; enrol in Play App Signing. |
| H5 | Soon | **Restrict the Firebase/Google API keys** (they are public client identifiers by design, in `lib/firebase_options.dart`, `android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist`). | Google Cloud Console → APIs & Services → Credentials → each "API key (auto created by Firebase)": Application restriction = Android apps (package `sy.techtoc.roboo` + SHA-1 of the release/upload key) or iOS apps (bundle id); API restrictions = only the Firebase APIs the app uses (FCM Registration, Firebase Installations). Also add the release SHA-1 to the Firebase Android app so Google Sign-In keeps working. |
| H6 | Backend | Confirm server-side rules the client relies on (unverifiable from here). | (a) rate-limit `auth/login`, `auth/forgot-password`, `auth/verify-code`, `enrollment/redeem`, `coupons/apply`; (b) every `orders/{id}`, `homework/{id}`, `notifications/{id}/read` checks ownership (the Postman notes say homework does: 404 for other sections); (c) `teacher/*` returns 403 to students; (d) `APP_DEBUG=false` in production; (e) Sanctum tokens expire (`sanctum.expiration`). |
| H7 | Backend | `ApiMediaUrlResolver` exists because the API returns `localhost` image URLs. | Set `APP_URL` correctly on the server so media URLs are absolute HTTPS URLs. |

## Fixed in code

| Area | Finding | Fix | Proof |
| --- | --- | --- | --- |
| Logging | `PrettyDioLogger` ran in release builds with `requestHeader: true` / `requestBody: true`: the bearer token, passwords and OTP codes went to logcat / Console. | Logger installed only when `kDebugMode`; headers never logged. | `test/features/auth/login_repo_test.dart` ("no request logger…"); `grep requestHeader: true lib` is empty. |
| Logging | FCM registration token and full notification payload logged. | Removed / reduced to the payload `type`. | `notification.dart`. |
| Secrets in tree | 4 Sanctum tokens + 18 password fields (5 distinct values) in the Postman collection. | Replaced with `<REDACTED_SANCTUM_TOKEN>` / `<password>`. | Secret-pattern scan over all tracked files finds none. |
| Token storage | Bearer token in plain SharedPreferences (readable from backups and rooted devices). | Token in Android Keystore / iOS Keychain via `flutter_secure_storage`. An existing token migrates once (written first, then removed). A fresh install clears any keychain token left over from an uninstall. A storage failure starts signed out instead of crashing. | `test/core/token_vault_test.dart`. |
| Backups | `allowBackup` defaulted to true. | `allowBackup="false"`, `fullBackupContent="false"`, `data_extraction_rules.xml` excluding all domains (Android 12+). | Merged release manifest. |
| Session | A 401 on an authenticated request never cleared the stored token. | `SessionStore.clear()` before bouncing to login. | `test/core/auth_interceptor_test.dart`. |
| Session | An offline app start deleted the session. | Only an explicit 401 ends it. | `test/features/auth/token_cubit_test.dart`. |
| Auth UX / enumeration | Wrong-password message came from the server key or "Unauthorized". | One fixed, localized "Incorrect email or password." | `test/features/auth/login_cubit_test.dart`. |
| File system | Attachment file names come from server URLs; `.`/`..` were not rejected. Not exploitable (rename fails), but unsafe. | Rejected; falls back to `attachment`. | `test/core/file_downloader_test.dart`. |
| Permissions | INTERNET was only present because a plugin's manifest merged it in. | Declared explicitly. | Manifest. |
| Permissions | Plugins merged in `READ_MEDIA_IMAGES/VIDEO/AUDIO` (`open_filex`, a Google Play policy rejection risk) and `USE_BIOMETRIC/USE_FINGERPRINT` (`flutter_secure_storage`). The app uses none of them. | Removed with `tools:node="remove"`. Merged manifest now: INTERNET, ACCESS_NETWORK_STATE, POST_NOTIFICATIONS, VIBRATE, WAKE_LOCK, C2DM RECEIVE, the dynamic-receiver permission. | Merged manifest after `flutter build apk`. |
| Permissions | `open_filex` also merged in `READ_EXTERNAL_STORAGE` (maxSdk 32), missed in the first pass. | Removed (D38). | `aapt2 dump badging` of the release APK. |
| Session | Cart, favorites and unread count of the previous user stayed in memory after logout. | Dropped on every sign-in/sign-out (D32). | `test/core/user_scoped_state_test.dart`. |
| iOS privacy | Missing `NSPhotoLibraryUsageDescription` / `NSCameraUsageDescription` (App Store rejection). | Added. | `plutil -lint` OK. |

## Reviewed, no change needed

- **Transport**: every endpoint is `https://` (`Urls.baseUrl` is a compile-time HTTPS constant);
  no `badCertificateCallback` override, no `usesCleartextTraffic`, no custom `HttpOverrides`.
  Certificate pinning is not used. Optional; it adds rotation risk and is not recommended
  without a pin-rotation plan.
- **Third-party hosts**: `FileDownloader` uses its own Dio, so the bearer token is never sent
  to the attachment host. Google Sign-In sends only the ID token to `auth/google`.
- **Authorization in the client**: the app never decides access itself; it renders what the
  API returns and treats 403 as "not allowed" without logging out. Teacher endpoints are not called.
- **Input validation**: forms validate email/password/phone for UX (`core/utils/validation.dart`);
  the server is the boundary (422 handled by `ErrorHandler`).
- **Screenshots**: the lesson video screen blocks screenshots via `SecureScreen` (`no_screenshot`).
- **Release flags**: `debugShowCheckedModeBanner: false`; no `android:debuggable`; logging off in release.
  `flutter build apk --release` succeeds (debug-key fallback until H4 is done).
- **Dependencies**: `dart pub outdated --json --show-all` over 178 packages: none affected by a
  security advisory, retracted, or discontinued (2026-12-15).
- **Git history**: no keystore, `key.properties`, `.env`, private key or service-account file was
  ever committed. Firebase config files are committed. They are client config, not secrets (see H5).

## Residual risks (accepted, documented)

- `CacheHelper` still stores the cached user profile JSON (name, email, birthdate) in plain
  SharedPreferences. It is not a credential and backups are now off. Moving it would add async
  reads to several screens.
- `developer.log` calls remain for diagnostics; they print nothing in release builds.
