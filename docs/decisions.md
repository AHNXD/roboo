# Decisions log

Choices made during the takeover without asking, with the reason. Newest last.

| # | Date | Decision | Why |
| --- | --- | --- | --- |
| D1 | 2026-12-15 | Tag `pre-takeover` on `56439c4` and branch `takeover` from it. The two uncommitted working-tree changes (`analysis_options.yaml` analyzer excludes and a `pubspec.lock` refresh from the newer SDK) are carried over and committed in Phase 1. | Both are harmless tooling changes the user already had locally; reverting them would just reappear on the next `pub get`. |
| D2 | 2026-12-15 | Use a single `docs/decisions.md` (this file) rather than one ADR file per decision. | The user named this file explicitly. |
| D3 | 2026-12-15 | `CLAUDE.md` is the single source of agent instructions; `AGENTS.md` is a 5-line pointer to it. | Two rule files drift apart; the old `AGENTS.md` already contradicted the code (see audit §6). |
| D4 | 2026-12-15 | Deleted `.ai/architecture.md`, `.ai/code-style.md`, `.ai/skills.md`, `add_feature_prompt.txt`. | Their still-true rules are now in `CLAUDE.md`; the rest was outdated or duplicated the integration skill. |
| D5 | 2026-12-15 | Moved the API material to `docs/api/` (Postman collection, endpoint digest, feature mapping, two backend docs) and `.ai/todo.md` to `docs/archive/`. Each got a banner saying how far to trust it. | Useful reference, but too long and partly dated for an always-loaded rules file. |
| D6 | 2026-12-15 | Kept `.claude/skills/api-feature-integration/` and fixed its outdated claims (paths, singleton list, `temp_*`, my-courses). | Its code templates match the real `news`/`courses` code. |
| D7 | 2026-12-15 | The `android.builtInKotlin` / `android.newDsl` lines the Flutter migrator added to `android/gradle.properties` during the baseline build are kept and committed with the build fix in Phase 4. | They are required for AGP 9 with the `kotlin-android` plugin. |
| D8 | 2026-12-15 | Upgraded the Android toolchain (Gradle 9.3.1, AGP 9.1.0, built-in Kotlin) instead of installing an older JDK. | Android Studio ships JDK 25, the only JDK on the machine; the user's other project already uses this exact combination. Built-in Kotlin was required because transitive plugins (`package_info_plus` 10) rely on it. |
| D9 | 2026-12-15 | Release signing reads `android/key.properties` if present, else falls back to the debug key. | Keeps `flutter run --release` working while making real signing a file drop, not a code change. |
| D10 | 2026-12-15 | `flutter pub upgrade` within existing constraints, plus majors only where the build required them (`font_awesome_flutter` 11, `image_cropper` 14). Other majors (firebase 5/17, google_fonts 9, ...) left alone. | Minimum change needed to compile; majors carry behavior risk. |
| D11 | 2026-12-15 | A 401 from credential endpoints (`auth/login`, `auth/google`, `auth/register`, `auth/verify-code`, `auth/resend-verification`, `auth/forgot-password`, `auth/reset-password`, `auth/me`) is passed through; every other 401 clears the session and bounces to login as before. `auth/logout` keeps the bounce. | The API uses 401 for wrong credentials (Postman error cases); guests hitting protected screens should still land on login. |
| D12 | 2026-12-15 | `TokenCubit` ends the session only on `UnauthorizedFailure`; offline/5xx at startup keep the user signed in. | Logging users out because the network was down was a bug; screens already show their own error/retry states. |
| D13 | 2026-12-15 | `SafeEmit` now overrides `emit` (not just a `safeEmit` helper), and every cubit mixes it in. | Fixes the emit-after-close crash at its root, without touching ~100 call sites. |
| D14 | 2026-12-15 | Wrong-password login shows a fixed `login_invalid_credentials` message (en + ar). | The 401 message is undocumented and must not reveal whether the email exists. |
| D15 | 2026-12-15 | Request logging is on only in debug builds and never logs headers. The API host is `--dart-define=API_HOST` with the old value as default. | Release logs leaked tokens and passwords; the host was a hard-coded value that belongs in build config. |
| D16 | 2026-12-15 | Tests use `flutter_test` only, with hand-written fakes and a fake Dio adapter; no mocking package added. | No new dependency; a fake that `implements` the interface breaks at compile time when the interface changes. |
| D17 | 2026-12-15 | iOS usage strings are written in English only, with no `InfoPlist.strings` localization. | The project has no iOS localization files yet. Adding Arabic ones is a product copy task. |
