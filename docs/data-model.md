# Data model (provisional until `supabase/migrations/` exists)

Mirrors `lib/models/models.dart`. The migration SQL is the source of truth once it exists; update this file to match.
Every table has `user_id uuid not null references auth.users`, an `id uuid primary key`, `created_at`, `updated_at`,
and row-level security with the policy `user_id = auth.uid()` for select, insert, update and delete.
Enum columns store the Dart enum's `name` (asset class stores its `key`, e.g. `cash`, `property`, `equity`).
The onboarding Shariah question maps to `profiles.islamic_only` ("Yes, strictly" and "Prefer it" = true, "No preference" = false). See decisions D6, D7.

| Table | Columns (from the Dart model) |
|---|---|
| `profiles` (one row per user, `user_id` is the key) | display_name, city, is_filer, islamic_only, nisab_basis (`silver`/`gold`), explanation_mode (`answer`/`reasoning`), capture_mode, risk_profile (`conservative`/`balanced`/`growth`, null until onboarding is done), view_density (`simple`/`detailed`) |
| `holdings` | name, subtitle, asset_class, value, invested, valuation_source (`market`/`contractual`/`manual`/`estimated`), liquidity (`instant`/`days`/`weeks`/`locked`), last_priced, quantity, unit, unit_price, day_change_pct, shariah (`compliant`/`nonCompliant`/`review`/`notApplicable`), zakatable, zakat_basis_note, institution, notes, income_per_month, value_low, value_high, tags (text[]) |
| `liabilities` | name, institution, outstanding, monthly_payment, rate_pct, ends_on, is_islamic, zakat_deductible |
| `goals` | name, icon, target_today, saved, target_date, monthly, inflation_pct, note |
| `committees` | name, monthly_amount, members, current_month, my_payout_month, organiser, started_on |
| `activity_log` | message, created_at (append-only audit trail, same entries `AppState` writes today) |
| `debate_sessions` (added with step 9, not now) | question, ticker, as_of, verdict, claims (jsonb), evidence (jsonb), model tag, created_at |

Not stored: signals (SMS/email auto-capture is out of scope), market rates and nisab constants (stay in `Rates`), the three pre-run demo debate sessions (stay in `agents.dart`).

## Seed
`seed_demo_portfolio()` is a database function that copies the demo holdings, liabilities, goals and committee from `demo_data.dart`
into the signed-in user's account. It runs only for `auth.uid()`.

## Rules
- Money values are numeric in PKR. Dates are `date` or `timestamptz`; the app's fixed demo date `kToday` is used only in demo mode.
- The anon key is public by design; security comes from row-level security, so every new table needs its policy in the same migration.
