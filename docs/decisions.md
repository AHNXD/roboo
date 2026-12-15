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
