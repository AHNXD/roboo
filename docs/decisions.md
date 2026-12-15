# Decisions log

Choices made during the takeover without asking, with the reason. Newest last.

| # | Date | Decision | Why |
| --- | --- | --- | --- |
| D1 | 2026-12-15 | Tag `pre-takeover` on `56439c4` and branch `takeover` from it. The two uncommitted working-tree changes (`analysis_options.yaml` analyzer excludes and a `pubspec.lock` refresh from the newer SDK) are carried over and committed in Phase 1. | Both are harmless tooling changes the user already had locally; reverting them would just reappear on the next `pub get`. |
| D2 | 2026-12-15 | Use a single `docs/decisions.md` (this file) rather than one ADR file per decision. | The user named this file explicitly. |
