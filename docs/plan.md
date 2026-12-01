# Plan: dynamic Flutter app with Supabase (manual entry only)

Branch for steps 1-6: `feature/supabase-auth-db` from `main` (merged, PR #2). Step 9 (live agent session) is on `feature/live-agent-session`.
The Status column is a summary; the evidence for each status (what was run, what was not) is in docs/progress.md. Scope limits are in CLAUDE.md.

| # | Step | Needs | Done when | Status |
|---|---|---|---|---|
| 0 | Setup: branch, read README, run tests, add CLAUDE.md and docs | - | `flutter test` result recorded in progress.md | done |
| 1 | Add `supabase_flutter` (pinned); `lib/core/config.dart` reads `SUPABASE_URL` and `SUPABASE_ANON_KEY` from `--dart-define`; demo mode when missing | - | App starts in both modes; README has the run command | done (demo mode and build checked; Supabase mode not run against the real project) |
| 2 | `PortfolioRepository` interface + `DemoRepository`; `AppState` loads from a repository, passed as an optional constructor argument defaulting to `DemoRepository` (D9); Goals, Committees and Liabilities routed through `AppState`; write methods async; loading and error states | - | 32 existing tests pass, new repository tests | done |
| 3 | Email and password sign-up/sign-in (Supabase Auth), auth gate between landing page and `AppShell`, sign-out in Settings; skipped in demo mode | Supabase project | Widget tests for the gate with a fake auth service | done (fake auth only) |
| 4 | `SupabaseRepository` for profiles, holdings, liabilities, goals, committees, activity_log; "Load demo portfolio" button calling `seed_demo_portfolio()` | Tables from the Supabase side | Repository tests against a fake client; manual check with a real account | done (fake gateway only; no manual check with a real account yet) |
| 5 | Manual-entry forms: add/edit/delete holdings (all 8 asset classes), liabilities, goals; revalue | 4 | Validation tested; writes appear in activity_log | done (tests only; not run in a browser) |
| 6 | Failure and empty states (no network, save error with rollback, empty portfolio, expired session); extend `test/layout_test.dart` to the new screens | 5 | `flutter analyze` clean, `flutter test` green | done (tests only; not run in a browser) |
| 6b | My rates and net-worth history (D10, D11): rates columns on `profiles` and "My rates" panel in Settings with sample-rate fallback and labels (zakat/nisab say which is used); `net_worth_snapshots` upserted daily in Supabase mode; Overview chart from real snapshots | Migrations 000003, 000004 applied | Mapper, fallback, snapshot and panel tests; layout at 5 widths x 2 themes; `flutter test` green | done (tests only; not run in a browser or against the real project) |
| 7 | Docs and AI log: README, docs/data-model.md, ai_usage_log.md | 6 | Docs match the code | done (docs checked against the SQL and code) |
| 8 | PR into `main`, teammate review | 7 | Merged | not started |
| 9 | Live agent session: `lib/services/mizan_api.dart` calling the backend `POST /ask`, replace the demo ask bar on the Agents page (no `_AskStub` exists in `lib/`; the bar is in `lib/pages/agents_page.dart`) [to confirm], store runs in `debate_sessions`, show failure messages (backend not reachable, model not running, answer rejected, Supabase offline). Files it will touch: `lib/services/mizan_api.dart` (new), `lib/core/config.dart` (`MIZAN_API_URL`), `lib/pages/agents_page.dart`, and the repository code (`repository.dart`, `supabase_repository.dart`) if `debate_sessions` is persisted. `debate_sessions` does not exist yet: it is described in `docs/data-model.md` only and no file in `supabase/migrations/` creates it, so persisting needs a new migration | The `POST /ask` contract agreed in the backend repo (`docs/api-guide.md`, `docs/api-plan.md`); backend built and running | Demo with a failure case; demo mode still works offline | in progress: app side done (2026-10-16) and checked with fakes, a mocked backend and `flutter build web`; **not yet run against the real backend or in a browser**; storing runs in `debate_sessions` not done (no migration written). The ask bar replaced is `_AskComposer` in `agents_page.dart` (there was no `_AskStub`); the live UI is `lib/widgets/live_ask.dart` |
| 10 | Live debate view: FaithfulTrader's `POST /debate` and `GET /debate/{id}/faithfulness` through `lib/services/mizan_api.dart`, optional `MIZAN_DEBATE_URL` (D14); debate section on the Agents page | The FaithfulTrader API in the backend repo (`trader/`, backend D19) | Recorded replies drive the tests; demo mode unchanged | done with recorded replies and fakes, plus one headless-Chromium run against both APIs with a fake model (2026-12-01, branch `claude/project-thread-5s7d6l`); **not run against a real model** |

## Supabase side (done by Claude in the project chat through the connector)
Project, tables, RLS, `seed_demo_portfolio()`, security advisor check, and the SQL files to commit under `supabase/migrations/`.
Hand-off to this repo: project URL and anon key (passed with `--dart-define`, never committed).

## Out of scope for now
SMS/email/notification capture, Inbox going live, model deployment, fine-tuning, faithfulness scorers.
