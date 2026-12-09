# Data model

Matches the schema applied to the Supabase project on 2026-10-15, and was re-read against the four migration files in step 7.
Migrations 000005 (D15) and 000006 (D18-D20, `20261209000006_onboarding_and_proposals.sql`) are in `supabase/migrations/`
and described at the end of this file; **000006 has not been applied to the project** (and 000005 was not applied from
this repo). The source of truth is the SQL in
`supabase/migrations/` (`20261015000001_core_tables.sql`, `20261015000002_seed_demo_portfolio.sql`,
`20261015000003_profile_rates.sql`, `20261015000004_net_worth_snapshots.sql`); if the two
disagree, the SQL wins and this file must be fixed. The Dart side is `lib/models/models.dart` and `lib/models/profile.dart`.

## Conventions
- **Enums** are stored as `text` with a `check` constraint, holding the Dart enum's `name` (for example `nonCompliant`,
  `notApplicable`). The asset class stores `AssetClass.key` (`cash`, `property`, ...), which equals its name.
- **Money** is `numeric` in PKR; it comes back to the app as a JSON number.
- **Dates:** `date` columns (`ends_on`, `target_date`, `started_on`) have no time or zone. `timestamptz` columns
  (`last_priced`, `created_at`, `updated_at`) are instants; the app sends them in UTC.
- **Ids:** every table except `profiles` has `id uuid primary key default gen_random_uuid()`. The Dart id of a
  loaded row is this uuid.
- **Owner:** every table has `user_id uuid not null references auth.users (id) on delete cascade`. On every table
  except `profiles` it has `default auth.uid()`, so the app never sends `user_id` on inserts.
- **`demo_key text`** on holdings, liabilities, goals and committees: set only on rows copied by
  `seed_demo_portfolio()` (the Dart demo id, for example `eq-mebl`), null otherwise. `unique (user_id, demo_key)`.
- **`created_at`, `updated_at`** default to `now()`; a `before update` trigger (`set_updated_at()`) refreshes
  `updated_at` on profiles, holdings, liabilities, goals and committees. `activity_log` has `created_at` only.

## Row-level security
RLS is enabled on every table, and every policy is `to authenticated` with `(select auth.uid()) = user_id`.
The anon key alone reads nothing. `seed_demo_portfolio()` is `security invoker`, so the same policies apply inside it.

| Table | select | insert | update | delete |
|---|---|---|---|---|
| `profiles` | own row | none (created by the sign-up trigger) | own row | none |
| `holdings`, `liabilities`, `goals`, `committees` | own rows | own rows | own rows | own rows |
| `activity_log` | own rows | own rows | none | none (add-only) |
| `net_worth_snapshots` | own rows | own rows | own rows | none |
| `debate_sessions` | own rows | own rows | none | own rows |
| `portfolio_proposals` | own rows | own rows | own rows | none |

## Tables

### `profiles` (one row per user; `user_id` is the primary key)
Created by the trigger `on_auth_user_created` (function `handle_new_user()`, security definer) after an insert into
`auth.users`; it copies `display_name` from the sign-up metadata. The app reads and updates the row, never inserts it.

| Column | Type | Default | Constraint |
|---|---|---|---|
| user_id | uuid | | primary key, references auth.users |
| display_name | text | null | |
| city | text | null | |
| is_filer | boolean | false | not null |
| islamic_only | boolean | true | not null |
| nisab_basis | text | `silver` | `silver`, `gold` |
| explanation_mode | text | `answer` | `answer`, `reasoning` |
| capture_mode | text | `manual` (decision D2) | `manual`, `review`, `trusted` |
| risk_profile | text | null (until onboarding) | `conservative`, `balanced`, `growth` |
| view_density | text | `simple` | `simple`, `detailed` |
| gold_per_tola | numeric | null | null or `> 0` (PKR per tola, D10) |
| silver_per_tola | numeric | null | null or `> 0` (PKR per tola) |
| usd_pkr | numeric | null | null or `> 0` |
| policy_rate | numeric | null | null or `0..100` (percent) |
| rates_updated_at | timestamptz | null | set by the app when the user saves "My rates" |
| created_at, updated_at | timestamptz | now() | not null |

The onboarding Shariah question maps to `islamic_only` ("Yes, strictly" and "Prefer it" = true, "No preference" = false). See D6, D7.
`display_name` and `city` are not edited by the app yet. A null rate means "not set": the app uses the sample
value from `Rates` and labels it "Sample rate" (D10).

### `holdings`
| Column | Type | Default | Constraint |
|---|---|---|---|
| id | uuid | gen_random_uuid() | primary key |
| user_id | uuid | auth.uid() | not null |
| demo_key | text | null | unique with user_id |
| name | text | | not null, `length(trim(name)) > 0` |
| subtitle | text | `''` | not null |
| asset_class | text | | `cash`, `property`, `equity`, `gold`, `committee`, `funds`, `savings`, `foreign` |
| value | numeric(18,2) | | not null, `>= 0` |
| invested | numeric(18,2) | 0 | not null, `>= 0` |
| valuation_source | text | `manual` | `market`, `contractual`, `manual`, `estimated` |
| liquidity | text | `instant` | `instant`, `days`, `weeks`, `locked` |
| last_priced | timestamptz | now() | not null |
| quantity | numeric(20,8) | null | |
| unit | text | null | |
| unit_price | numeric(18,4) | null | |
| day_change_pct | numeric(8,2) | 0 | not null |
| shariah | text | `notApplicable` | `compliant`, `nonCompliant`, `review`, `notApplicable` |
| zakatable | boolean | true | not null |
| zakat_basis_note | text | null | |
| institution | text | `''` | not null |
| notes | text | null | |
| income_per_month | numeric(18,2) | 0 | not null |
| value_low, value_high | numeric(18,2) | null | `value_low <= value_high` when both are set |
| tags | text[] | `'{}'` | not null |
| created_at, updated_at | timestamptz | now() | not null |

Index: `holdings_user_id_idx (user_id)`.

### `liabilities`
| Column | Type | Default | Constraint |
|---|---|---|---|
| id, user_id, demo_key | as holdings | | |
| name | text | | not null, non-blank |
| institution | text | `''` | not null |
| outstanding | numeric(18,2) | | not null, `>= 0` |
| monthly_payment | numeric(18,2) | 0 | not null, `>= 0` |
| rate_pct | numeric(6,2) | 0 | not null, `>= 0` |
| ends_on | date | | not null |
| is_islamic | boolean | false | not null |
| zakat_deductible | boolean | false | not null |
| created_at, updated_at | timestamptz | now() | not null |

Index: `liabilities_user_id_idx (user_id)`.

### `goals`
| Column | Type | Default | Constraint |
|---|---|---|---|
| id, user_id, demo_key | as holdings | | |
| name | text | | not null, non-blank |
| icon | text | `🎯` | not null |
| target_today | numeric(18,2) | | not null, `> 0` |
| saved | numeric(18,2) | 0 | not null, `>= 0` |
| target_date | date | | not null |
| monthly | numeric(18,2) | 0 | not null, `>= 0` |
| inflation_pct | numeric(6,2) | 0 | not null (no sign check) |
| note | text | null | |
| created_at, updated_at | timestamptz | now() | not null |

Index: `goals_user_id_idx (user_id)`.

### `committees` (BC / kameti)
| Column | Type | Default | Constraint |
|---|---|---|---|
| id, user_id, demo_key | as holdings | | |
| name | text | | not null, non-blank |
| monthly_amount | numeric(18,2) | | not null, `> 0` |
| members | integer | | not null, `> 1` |
| current_month | integer | | not null, `>= 1` |
| my_payout_month | integer | | not null, `>= 1`, and `my_payout_month <= members` |
| organiser | text | `''` | not null |
| started_on | date | | not null |
| created_at, updated_at | timestamptz | now() | not null |

Index: `committees_user_id_idx (user_id)`.

### `activity_log` (add-only audit trail)
| Column | Type | Default | Constraint |
|---|---|---|---|
| id | uuid | gen_random_uuid() | primary key |
| user_id | uuid | auth.uid() | not null |
| message | text | | not null, non-blank |
| created_at | timestamptz | now() | not null |

No `updated_at` and no update or delete policy: entries are only ever added. Index: `activity_log_user_created_idx (user_id, created_at desc)`.

### `net_worth_snapshots` (one reading per user per day, D11)
| Column | Type | Default | Constraint |
|---|---|---|---|
| id | uuid | gen_random_uuid() | primary key |
| user_id | uuid | auth.uid() | not null |
| snapshot_date | date | | not null, unique with user_id |
| total_assets | numeric | | not null, `>= 0` |
| total_liabilities | numeric | | not null, `>= 0` |
| net_worth | numeric | | not null |
| created_at, updated_at | timestamptz | now() | not null (`updated_at` by trigger) |

Written by the app as an upsert on `(user_id, snapshot_date)` (date = `AppState.today`'s calendar date) after a
load and after each successful holding or liability write, when there is at least one holding. No delete policy.

### `debate_sessions` (added with plan step 9, not now)
question, ticker, as_of, verdict, claims (jsonb), evidence (jsonb), model tag, created_at.

## Not stored
Signals (SMS/email auto-capture is out of scope, D2), market quotes (KSE-100 and the rest of the market rail stay
sample data); the sample fallback rates stay in `Rates` (the user's own rates are on `profiles`, D10), the three
pre-run demo debate sessions (stay in `agents.dart`).

## Seed: `seed_demo_portfolio()`
`security invoker` with `search_path = ''`, executable by `authenticated` only (revoked from `public` and `anon`).
For `auth.uid()` (raises `42501` when not signed in) it copies the demo data from `demo_data.dart`: 28 holdings,
2 liabilities, 1 committee and 4 goals, each with its Dart id in `demo_key`, plus one `activity_log` entry
"Loaded the demo portfolio". `last_priced` is set relative to `now()` so staleness looks as in demo mode.
If the user already has any holding it changes nothing.

Returns `jsonb`: `{"seeded": true, "holdings": 28, "liabilities": 2, "committees": 1, "goals": 4}` or
`{"seeded": false, "reason": "portfolio is not empty"}`.

## Rules
- The fixed demo date `kToday` is used only in demo mode.
- The anon key is public by design; security comes from row-level security, so every new table needs its policies in
  the same migration.

### `debate_sessions` and `profiles.model_backend` (D15, migration 000005)
`profiles.model_backend` text, `local` | `claude` | `codex`, default `local`: the AI-models switch.
`debate_sessions`: one row per finished debate. `run_id` (the debate service's id, unique per user), `ticker`, `as_of`,
`horizon_days` (1, 2, 5), `level` (L0-L2), `backend`, `provider`, `model`, `plain_direction`, `final_direction`,
`final_confidence` (0-1), `abstained`, `faith_composite` (0-1), `payload` (the whole `POST /debate` reply, jsonb),
`created_at`. RLS: select, insert and delete own rows.

### Onboarding answers, `holdings.ticker` and `portfolio_proposals` (D18-D20, migration 000006, not applied yet)
New `profiles` columns, all nullable ("not answered"), written by the app with their own update (`investorToRow`):

| Column | Type | Constraint |
|---|---|---|
| goal | text | null or `growth`, `income`, `stability`, `preserve` |
| horizon | text | null or `under_1y`, `1_3y`, `3y_plus` |
| investable_amount | numeric(18,2) | null or `> 0` (the app also refuses more than PKR 1 trillion) |
| monthly_topup | numeric(18,2) | null or `>= 0` |
| experience | text | null or `beginner`, `intermediate`, `expert` |

`holdings.ticker` text, null by default: the PSX symbol of an equity. Checks `holdings_ticker_format`
(`^[A-Z0-9][A-Z0-9.-]{0,11}$`) and `holdings_ticker_equity_only` (null unless `asset_class = 'equity'`). The app sends the
column in equity rows only.

`portfolio_proposals`: one row per accepted starter portfolio (the app writes nothing on "Not now").

| Column | Type | Default | Constraint |
|---|---|---|---|
| id | uuid | gen_random_uuid() | primary key |
| user_id | uuid | auth.uid() | not null, references auth.users, on delete cascade |
| created_at | timestamptz | now() | not null |
| request | jsonb | | not null: the `POST /advise/starter` body as sent, plus `accepted_variant` (`main`, `safer`, `riskier`) and `accepted_plan_id` |
| reply | jsonb | | not null: the last `/advise/...` reply as received (job, advice, warning) |
| accepted | boolean | false | not null |
| accepted_at | timestamptz | null | set exactly when `accepted` is true |

Index `portfolio_proposals_user_created (user_id, created_at desc)`. RLS: select, insert and update own rows; no delete.

Plan F2 (D27) also stores an applied portfolio review here, with no schema change: `request` is the `POST /advise/portfolio`
body as sent plus `kind` = `portfolio`, `accepted_candidate` and `accepted_plan_id`; `reply` is the last reply as received.
