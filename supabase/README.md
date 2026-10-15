# Supabase (project `mizan-fyp`)

- Project URL: https://fstougvgnzkmbrhkuuhm.supabase.co (region ap-south-1, Mumbai, free plan)
- The anon key is passed with `--dart-define=SUPABASE_ANON_KEY=...` and is not committed. Copy it from
  the dashboard: Project Settings > API Keys.
- Migrations in `migrations/` were applied to the project on 2026-10-15 in this order:
  1. `20261015000001_core_tables.sql`: profiles, holdings, liabilities, goals, committees, activity_log,
     row-level security (each user sees only rows where `user_id = auth.uid()`), `updated_at` triggers,
     and a sign-up trigger that creates the user's `profiles` row.
  2. `20261015000002_seed_demo_portfolio.sql`: `seed_demo_portfolio()`, callable by signed-in users only.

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
