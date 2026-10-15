# Pull request: `feature/supabase-auth-db` into `main`

## Before
A static front-end demo: every number came from hard-coded demo data, there were no accounts and nothing was saved.

## After
- **Supabase auth:** email and password sign-up and sign-in, an auth gate, sign-out in Settings, expired-session handling.
- **Per-user data with RLS:** profiles, holdings, liabilities, goals, committees, activity log and net-worth snapshots, each table with row-level security (`user_id = auth.uid()`).
- **Repository pattern with demo fallback:** pages talk to `AppState`, `AppState` talks to a `PortfolioRepository` (`DemoRepository` or `SupabaseRepository`). With no keys the app runs on demo data as before.
- **Manual entry:** add, edit, delete and revalue holdings (all 8 asset classes), liabilities, goals and committees. Failed saves roll back with a visible message. Loading, empty and error states exist for the data screens.
- **My rates (D10):** user-entered gold, silver, USD/PKR and policy rate, with a labelled sample-rate fallback (zakat and nisab say which one they used).
- **Daily net-worth snapshots (D11):** the Overview chart is drawn from real snapshots in Supabase mode.

## How
Steps (see `docs/plan.md`, evidence in `docs/progress.md`):
0. Setup: branch, README read, baseline tests, CLAUDE.md and docs.
1. `supabase_flutter` pinned; `AppConfig` reads `SUPABASE_URL` and `SUPABASE_ANON_KEY` from `--dart-define`; demo mode when missing.
2. `PortfolioRepository` and `DemoRepository`; `AppState` loads from a repository; loading and error states.
3. Sign-up and sign-in through Supabase Auth, auth gate, sign-out.
4. `SupabaseRepository` for all tables, plus "Load demo portfolio" calling `seed_demo_portfolio()`.
5. Manual-entry forms and validation mirroring the SQL check constraints.
6. Failure and empty states: timeouts, session expiry, rollback, empty portfolio.
6b. My rates and daily net-worth snapshots.
7. Docs: README, data model, decisions D1 to D11, AI usage log.

Migrations in `supabase/migrations/`:
- `20261015000001_core_tables.sql`
- `20261015000002_seed_demo_portfolio.sql`
- `20261015000003_profile_rates.sql`
- `20261015000004_net_worth_snapshots.sql`

Run modes:
```
flutter pub get
flutter run -d chrome                                   # demo mode, no keys, nothing saved
flutter run -d chrome --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...   # Supabase mode
```

## Verified
Run on 2026-10-15 on this branch:
- `flutter analyze`: no issues.
- `flutter test`: 345 passed, 1 skipped (the golden suite, skipped by default).
- `flutter build web`: built successfully.

## NOT verified
- **No live Supabase calls.** `SupabaseClientGateway`, `SupabaseAuthService`, the upserts, RLS from the app, `seed_demo_portfolio()` and the error codes the real project returns were only exercised against in-memory fakes.
- **No browser run** in demo or Supabase mode. Layout was checked by widget tests with a test font only.
- **Manual checklist not run:** `docs/manual-test-checklist.md` (status NOT RUN YET) is the remaining step before merge.

## Known limitations
- Session restore after a browser refresh was not observed.
- The Supabase advisor warning "Leaked Password Protection Disabled" is a dashboard setting not yet enabled.
- Manual entry only; SMS and email auto-capture are out of scope, and the Inbox stays on demo data.
- The AI/LLM features are not built; the Agents page shows pre-run examples only (backend repo, step 9).

## Secrets
No keys or secrets are in the repo. The Supabase URL and anon key are passed with `--dart-define` at run time, and the service-role key is never used by the app. (`supabase/README.md` records the public project URL, which is not a secret.)
