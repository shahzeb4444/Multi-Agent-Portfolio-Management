# Mizan Flutter app — FYP (FAST NUCES Islamabad)

Flutter web app for a Pakistani portfolio manager and the product surface of an FYP on faithfulness of
multi-agent financial debate. Today it is a front-end proof of concept on hard-coded demo data. Background: @README.md.
Task list and status: @docs/plan.md and @docs/progress.md. Data model: @docs/data-model.md.
Decisions and their reasons: @docs/decisions.md.

## Current scope
Make the app dynamic with **Supabase** (sign-in, saved data) using **manual entry only**.
Out of scope until the team says otherwise (ask first if a task needs any of these):
- Reading bank SMS, email or notifications (the data-ingestion layer). The Inbox page stays on demo data, labelled "coming later".
- Model code, fine-tuning, faithfulness scoring, Shariah index extensions, and any direct call to Ollama. The model runs only behind the backend (separate repo Muhammadisam-13/Multi_Agent_Portfolio_Management_Backend, owned by Isam).

Allowed for plan step 9 only: the app may call the backend HTTP API through one client file, `lib/services/mizan_api.dart`, with the base URL set by a `MIZAN_API_URL` `--dart-define`. There is no default: when it is missing the Agents page stays on its pre-run demo sessions and makes no network call (D13). Plan step 10 (D14) adds the debate calls (`POST /debate`, `GET /debate/{id}/faithfulness`) to the same file, with an optional `MIZAN_DEBATE_URL` that falls back to `MIZAN_API_URL`. Plan step 12 (D16) adds `POST /route` and `POST /lookup` (the Market data and Analysis search bars) on the debate service, in the same file.
Do not invent product details that are not in README.md, the docs or the user's message.

## Stack
- Flutter (Dart `^3.13.2`), web first. State: the existing `AppState` ChangeNotifier plus `AppScope` (no state-management package unless the team agrees).
- Supabase (Auth + Postgres with row-level security) through `supabase_flutter`, pinned.
- Tests: `flutter test` (golden tests are skipped by default, see `dart_test.yaml`).

## Commands (Windows PowerShell)
```
flutter pub get
flutter analyze
flutter test
flutter run -d chrome --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=... --dart-define=MIZAN_API_URL=http://localhost:8000
flutter run -d chrome --dart-define=MIZAN_API_URL=http://localhost:8000 --dart-define=MIZAN_DEBATE_URL=http://localhost:8001   # live debate (D14)
flutter run -d chrome        # no keys = demo mode, as today
```

## Hard rules
1. **Never commit secrets.** The Supabase URL and anon key come from `--dart-define`. The service-role key never enters this repo or the app. Add any local env file to `.gitignore`.
2. **Demo mode must keep working.** With no keys the app runs on demo data exactly as today. `DemoRepository` backs the existing tests.
3. **All 32 existing tests must keep passing.** Run `flutter analyze` and `flutter test` before every commit. Do not skip, delete or weaken a test to get green.
4. **Pages talk to `AppState`; `AppState` talks to a `PortfolioRepository`.** No Supabase calls inside widgets.
5. **Every number stays dated and attributed** (valuation source, last priced). Keep the product's honesty rules from README.md.
6. **Row-level security on every table**, policy `user_id = auth.uid()`. Schema changes are SQL files in `supabase/migrations/`, never dashboard-only edits.
7. **Failures are shown, not hidden:** save errors roll back with a visible message; loading, empty and error states exist for every data screen.
8. Keep the existing visual style: use `AppTheme`, `AppPalette` and the widgets in `lib/widgets/common_widgets.dart`. No new UI package without asking.
9. **The live-session feature must leave demo mode working offline**, and every API failure shows a readable message (backend not reachable, model not running, answer rejected, Supabase offline).

## Repo layout (target)
```
lib/
  core/       app_state.dart, config.dart (dart-define keys)
  data/       demo_data.dart, agents.dart, repository.dart (interface + DemoRepository), supabase_repository.dart
  models/     models.dart
  pages/      one file per screen
  widgets/    shared widgets
  theme/
supabase/migrations/   SQL schema, RLS policies, seed function
docs/                  plan, progress, data-model, decisions, ai_usage_log
test/
```

## Commits
- **Never run `git push`** (including force-push), and do not open a PR. The human team member pushes. Commit locally, and only when asked.

## Working agreements
- One task from docs/plan.md per session. Work in small steps and run flutter analyze and flutter test after each change; stop and ask if a task needs something outside the current scope.
- Small commits with meaningful messages on a short-lived branch (`feature/...`), PR into `main`, reviewed by a teammate. The rubric checks commit history from all members.
- The commit author is the human team member; do not change git identity.
- After each task: update `docs/progress.md` (what is done, what is not, how it was checked) and add a row to `docs/ai_usage_log.md`.
- Be honest in logs and docs about what is done. Never mark work done that has not been run and checked.
- When context gets long, finish the task, update docs/progress.md, commit, then `/clear` and start the next task by reading CLAUDE.md and docs/progress.md.

## Advisor feature plan
For the advisor screens (onboarding starter portfolio, Q2 and Q3), read docs/advisor/advisor-build-plan.md first (prompts F1 and F2), then advisor-plan.md and advisor-plan-v2.md. The backend routes are described in docs/advisor/advisor-starter-api.md, advisor-stock.md and advisor-portfolio.md (copied from the backend repo, trader/docs/advisor/). Recorded backend replies for tests are in test/fixtures/advisor/.
