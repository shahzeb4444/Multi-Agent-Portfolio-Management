# Supabase (project `mizan-fyp`)

- Project URL: https://fstougvgnzkmbrhkuuhm.supabase.co (region ap-south-1, Mumbai, free plan)
- The anon key is passed with `--dart-define=SUPABASE_ANON_KEY=...` and is not committed. Copy it from
  the dashboard: Project Settings > API Keys.
- Migrations in `migrations/` were applied to the project on 2026-10-15 in this order (3 and 4 from the project chat):
  1. `20261015000001_core_tables.sql`: profiles, holdings, liabilities, goals, committees, activity_log,
     row-level security (each user sees only rows where `user_id = auth.uid()`), `updated_at` triggers,
     and a sign-up trigger that creates the user's `profiles` row.
  2. `20261015000002_seed_demo_portfolio.sql`: `seed_demo_portfolio()`, callable by signed-in users only.
  3. `20261015000003_profile_rates.sql`: optional rate columns on `profiles` (`gold_per_tola`, `silver_per_tola`,
     `usd_pkr`, `policy_rate`, `rates_updated_at`), D10.
  4. `20261015000004_net_worth_snapshots.sql`: `net_worth_snapshots` with `unique (user_id, snapshot_date)` and RLS
     (select, insert, update own; no delete), D11.
  5. `20261205000005_model_backend_and_debates.sql`: `profiles.model_backend` (local, claude, codex; default local) and `debate_sessions` (saved debates, payload jsonb) with RLS (D15). Additive; apply in the SQL editor.
  6. `20261209000006_onboarding_and_proposals.sql` (**not applied yet**, plan F1): the onboarding answers on `profiles`
     (`goal`, `horizon`, `investable_amount`, `monthly_topup`, `experience`, each nullable with a check), `holdings.ticker`
     (PSX symbol, equities only) and `portfolio_proposals` (accepted starter portfolios, request and reply jsonb) with RLS
     (select, insert, update own; no delete), D18-D20. Additive; apply in the SQL editor after 5. Until it is applied, the
     onboarding answers and any equity write fail with a visible "Not saved" message; other writes keep working.

## Notes for the app
- Inserts can omit `user_id`; it defaults to `auth.uid()`.
- `profiles` has no insert or delete policy: the row exists from sign-up; the app reads and updates it.
- `activity_log` is append-only: select and insert only.
- `seed_demo_portfolio()` returns `{"seeded": true, "holdings": 28, ...}`, or `{"seeded": false}` if the
  user already has holdings. Seeded rows carry the Dart demo id in `demo_key`.
- New profiles default to `capture_mode = 'manual'` (decision D2), `view_density = 'simple'`, `islamic_only = true`;
  `risk_profile` is null until onboarding sets it.
- Email confirmation is on by default in Supabase Auth, so a new sign-up must click the email link before
  signing in (Authentication > Sign In / Providers to change this for demos).

## Checks run (2026-10-15)
- Security advisor: no findings. Performance advisor: only "unused index" notices, expected on empty tables.
- In a rolled-back transaction on the live project: seeding gave 28 holdings, 2 liabilities, 1 committee,
  4 goals; a second call returned `seeded: false`; a second user saw 0 of the first user's holdings; the anon
  key saw 0 rows. The same checks pass on a local Postgres 16 with a stub `auth` schema.

## Open items
- The advisor warning "Leaked Password Protection Disabled" is a dashboard setting (Authentication) that has not been enabled.
- The app has not yet been run against this project; see "Known limitations" in the root README.
