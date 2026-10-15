# Decisions log

Each entry: the decision, who made it and when, the reason, and how it is enforced. Mark lines written by Claude from a session as "team to confirm".

## D1. Supabase for the database and sign-in (Shahzeb, 2026-10-15)
- **Decision:** use Supabase (Auth + Postgres) as the app's database.
- **Reason:** named by the user; it gives sign-in, a hosted database and row-level security without writing a server.
- **Enforced by:** `supabase/migrations/`, CLAUDE.md rule 6.

## D2. Manual entry only; auto-capture is out of scope (Shahzeb, 2026-10-15)
- **Decision:** no SMS, email or notification reading for now. It belongs to the data-ingestion layer in the project slides and comes later.
- **Consequence:** no `signals` table; the Inbox stays on demo data and is labelled "coming later".

## D3. Demo mode stays (Claude proposal, team to confirm)
- **Decision:** without `--dart-define` keys the app runs on demo data as today.
- **Reason:** existing tests and a fallback demo need no network.

## D4. Model and agent work stay in the backend repo (Shahzeb, 2026-10-15)
- **Decision:** Qwen3 deployment and the API live in the backend repo on a separate branch; this repo only calls the API later (plan step 9).
- **Open point:** agree this scope with Isam before starting (the backend CLAUDE.md says no agents or API for now).

## D5. Fake MFA is demo-mode only (Shahzeb, 2026-10-15)
- **Decision:** the fake MFA screen is kept in demo mode only. In Supabase mode the flow is landing, email sign-in, onboarding, app shell. Real MFA is out of scope.
- **Reason:** the demo MFA accepts a fixed code and proves nothing; real sign-in replaces it.
- **Enforced by:** plan step 3 (auth gate).

## D6. Risk profile and Shariah choice stored on `profiles` (Shahzeb, 2026-10-15)
- **Decision:** the risk profile is stored as `profiles.risk_profile`; the onboarding Shariah choice maps to `profiles.islamic_only`.
- **Reason:** otherwise a returning user would see the quiz every session.
- **Enforced by:** `supabase/migrations/`, docs/data-model.md.

## D7. View density stored on `profiles` (Shahzeb, 2026-10-15)
- **Decision:** `viewDensity` is stored as `profiles.view_density`.

## D8. "Reset the demo" hidden in Supabase mode (Shahzeb, 2026-10-15)
- **Decision:** the "Reset the demo" control is hidden when the app runs against Supabase.
- **Reason:** it overwrites in-memory state and would disagree with saved data.

## D9. Repository refactor shape (Shahzeb, 2026-10-15)
- **Decision:** step 2 routes Goals, Committees and Liabilities through `AppState`, makes write methods async, and makes the repository an optional constructor argument (default `DemoRepository`) so tests that call `AppState()` still compile.
- **Reason:** CLAUDE.md rule 4, rollback on save failure (rule 7), and the 32 existing tests.
