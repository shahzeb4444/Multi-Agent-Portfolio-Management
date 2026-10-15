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
