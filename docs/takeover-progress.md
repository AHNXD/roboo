# Takeover progress

Resume here after a context clear. Branch `takeover`, baseline tag `pre-takeover`.

| Phase | Status | Commit |
| --- | --- | --- |
| 1 Audit → `docs/takeover-audit.md` | done | see git log "takeover(phase 1)" |
| 2 Rewrite instruction files | done | "takeover(phase 2)" |
| 3 Work plan → `docs/work-plan.md` | done | "takeover(phase 3)" |
| 4 Fix problems | done (W1–W20) | "takeover(phase 4)" commits |
| 5 Security review → `docs/security-audit.md` | done | "takeover(phase 5)" |
| 6 Shared widgets | done | "takeover(phase 6)" commits |
| 7 Independent review + final report | done | "takeover(phase 7)" |

## Baseline (2026-12-15)
analyze 0 errors / 5 warnings / 3 infos · tests: none · `flutter build apk --debug` fails (Java 25 vs Gradle 8.14).

## Notes for whoever resumes
- Build needs Gradle 9.3.1 / AGP 9.1.0 / google-services 4.4.3 / Kotlin 2.4.0 (the combination
  that works in sibling project `mk_academy` on this machine), fixed in Phase 4.

## After Phase 4
analyze 0 issues (stricter lints on) · 31 tests passing · `flutter build apk --debug` OK.

## After Phase 5
analyze 0 · 39 tests passing · debug and release APK build OK. Manual steps for the owner are in `docs/security-audit.md` (H1–H7).

## Phase 6 inventory (duplicates → one shared widget)

| Shared widget / helper (`lib/core/...`) | Copies before | After | Visual change |
| --- | --- | --- | --- |
| `widgets/load_more_indicator.dart` `LoadMoreIndicator` | 8 inline pagination spinners | 1 | none |
| `widgets/primary_button_loading.dart` `PrimaryButtonLoading` | 6 (4 private classes + 2 inline) | 1 | none |
| `widgets/exit_app_dialog.dart` `showExitAppDialog` | 2 exit dialogs | 1 | MainScreen back-press now shows the styled dialog (D22) |
| `widgets/code_entry_dialog.dart` `CodeEntryDialog` | 2 (course activation, school enrollment) | 1 | none |
| `utils/functions.dart` `showErrorMessage` / `showSuccessMessage` | 57 hand-coloured `messages()` calls | 2 helpers | 16 error snackbars #F44336 → #E24242; 10 success snackbars #81C784 → #4CAF50 (D23) |
| `widgets/skewed_icon_widget.dart` `SkewedIcon` | 2 classes of the same name | 1 (`iconSize` added) | none |

| `utils/resend_countdown.dart` `ResendCountdown` (Phase 7) | 3 identical OTP countdowns | 1 mixin | none |
| store `StoreActionFeedback` + `showCartActionFeedback` / `showFavoriteToggleFeedback` (Phase 7) | 2 cart + 3 favorite listeners | 1 widget, 2 functions | none |

Each has a test under `test/`. After Phase 6: analyze 0 · 53 tests passing.

## Phase 7 (independent review)
A fresh reviewer checked `pre-takeover..takeover` against the audit: no blockers, 6 should-fix,
4 nits. All fixed except where noted:
- Tracked Gradle report `android/build/...` untracked; `/android/build/` ignored.
- Skill `patterns.md` / `SKILL.md`: deleted widgets, "no tests" rule, cubit template without
  `SafeEmit`, legacy-URL and `CacheHelper` token statements corrected.
- Kotlin statements in CLAUDE.md / D7 / D8 aligned with the committed `gradle.properties`.
- D23 snackbar counts corrected (16 red, 10 green).
- FCM background handler gets `@pragma('vm:entry-point')` (old bug, D26).
- Missed duplicates merged: `ResendCountdown`, `StoreActionFeedback` (D25).
- `PrimaryButtonLoading.height` (never passed) removed; `SessionStore.clear` erases the cached
  user even when the token store fails.
- CLAUDE.md: image-URL rule narrowed to what the code does; `auth/me` 401 rule corrected.

Final: analyze 0 issues · 61 tests passing · format clean · debug and release APK build OK.
