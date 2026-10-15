# AI usage log

Record of generative-AI tool use, kept for the GenAI-use rubric item. Add one row after every Claude session.

| Date | Tool | What it was used for | What the team reviewed / changed |
|---|---|---|---|
| 2026-10-15 | Claude (project chat) | Read both repos and the project slides; wrote the integration plan, these docs and the Claude Code prompt list | _to fill in after review_ |
| 2026-10-15 | Claude Code (Sonnet 5.5) | Plan step 0: ran pub get/analyze/test, untracked `test/failures/`, read-only survey of main.dart, AppState, shell, onboarding, MFA, settings and tests, wrote the baseline survey in progress.md, added a Commits section to CLAUDE.md | _to fill in after review_ |
| 2026-10-15 | Claude Code (Sonnet 5.5) | Plan step 1: recorded decisions D5-D9, added `supabase_flutter` 2.18.3, `AppConfig`, demo-mode-safe init in `main.dart`, config tests, README run commands | _to fill in after review_ |
| 2026-10-15 | Claude Code (Opus 5.5) | Plan step 2: `PortfolioRepository`/`DemoRepository`, `AppState` load and optimistic writes with rollback, `LoadGate` and save-error banner, Goals/committee rerouted through `AppState`, 20 new tests in `test/repository_test.dart` | _to fill in after review_ |
| 2026-10-15 | Claude Code (Opus 5.5) | Plan step 3: `AuthService` (Supabase + fake), `SignInPage`, auth gate in `main.dart` (demo flow unchanged), account panel with sign-out and "not saved yet" note in Settings, 21 new tests in `test/auth_test.dart` (all on the fake; no real Supabase project used) | _to fill in after review_ |
| 2026-10-15 | Claude Code (Opus 5.5) | Plan step 4: aligned `docs/data-model.md` with the applied SQL; repository add/update/delete/seed; `supabase_mappers.dart` and `SupabaseRepository` on a testable gateway; Supabase mode in `main.dart` with per-user load and saved onboarding; empty Overview with "Load demo portfolio"; "Get started" landing label; `FakeAuthService` moved to `test/support/`; 72 new tests (all on fakes; the real Supabase project was not called) | _to fill in after review_ |
