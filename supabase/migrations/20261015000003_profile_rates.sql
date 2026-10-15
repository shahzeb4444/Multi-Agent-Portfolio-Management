-- User-entered reference rates (manual entry, no live feed). All optional: the app falls back to labelled sample rates when null.
alter table public.profiles
  add column if not exists gold_per_tola numeric check (gold_per_tola is null or gold_per_tola > 0),
  add column if not exists silver_per_tola numeric check (silver_per_tola is null or silver_per_tola > 0),
  add column if not exists usd_pkr numeric check (usd_pkr is null or usd_pkr > 0),
  add column if not exists policy_rate numeric check (policy_rate is null or (policy_rate >= 0 and policy_rate <= 100)),
  add column if not exists rates_updated_at timestamptz;
