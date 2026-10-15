# Plan: dynamic Flutter app with Supabase (manual entry only)

Branch for steps 1-6: `feature/supabase-auth-db` from `main`. Steps 7-8 (live agent session) come later, after the backend API exists.
Mark each step's status in docs/progress.md, not here. Scope limits are in CLAUDE.md.

| # | Step | Needs | Done when |
|---|---|---|---|
| 0 | Setup: branch, read README, run tests, add CLAUDE.md and docs | - | `flutter test` result recorded in progress.md |
| 1 | Add `supabase_flutter` (pinned); `lib/core/config.dart` reads `SUPABASE_URL` and `SUPABASE_ANON_KEY` from `--dart-define`; demo mode when missing | - | App starts in both modes; README has the run command |
| 2 | `PortfolioRepository` interface + `DemoRepository`; `AppState` loads from a repository, passed as an optional constructor argument defaulting to `DemoRepository` (D9); Goals, Committees and Liabilities routed through `AppState`; write methods async; loading and error states | - | 32 existing tests pass, new repository tests |
| 3 | Email and password sign-up/sign-in (Supabase Auth), auth gate between landing page and `AppShell`, sign-out in Settings; skipped in demo mode | Supabase project | Widget tests for the gate with a fake auth service |
| 4 | `SupabaseRepository` for profiles, holdings, liabilities, goals, committees, activity_log; "Load demo portfolio" button calling `seed_demo_portfolio()` | Tables from the Supabase side | Repository tests against a fake client; manual check with a real account |
| 5 | Manual-entry forms: add/edit/delete holdings (all 8 asset classes), liabilities, goals; revalue | 4 | Validation tested; writes appear in activity_log |
| 6 | Failure and empty states (no network, save error with rollback, empty portfolio, expired session); extend `test/layout_test.dart` to the new screens | 5 | `flutter analyze` clean, `flutter test` green |
| 6b | My rates and net-worth history (D10, D11): rates columns on `profiles` and "My rates" panel in Settings with sample-rate fallback and labels (zakat/nisab say which is used); `net_worth_snapshots` upserted daily in Supabase mode; Overview chart from real snapshots | Migrations 000003, 000004 applied | Mapper, fallback, snapshot and panel tests; layout at 5 widths x 2 themes; `flutter test` green |
| 7 | Docs and AI log: README, docs/data-model.md, ai_usage_log.md | 6 | Docs match the code |
| 8 | PR into `main`, teammate review | 7 | Merged |
| 9 (later) | Live agent session: `lib/services/mizan_api.dart` calling the backend `POST /ask`, replace `_AskStub`, store runs in `debate_sessions`, show failure messages (model down, bad citation) | Backend API from the other branch | Demo with a failure case |

## Supabase side (done by Claude in the project chat through the connector)
Project, tables, RLS, `seed_demo_portfolio()`, security advisor check, and the SQL files to commit under `supabase/migrations/`.
Hand-off to this repo: project URL and anon key (passed with `--dart-define`, never committed).

## Out of scope for now
SMS/email/notification capture, Inbox going live, model deployment, backend API, fine-tuning, faithfulness scorers.
