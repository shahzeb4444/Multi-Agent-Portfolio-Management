-- Mizan: core tables for manual entry (profiles, holdings, liabilities, goals, committees, activity_log).
-- Mirrors lib/models/models.dart and lib/core/app_state.dart. Enum columns store the Dart enum's `name`
-- (asset_class stores AssetClass.key). Money is numeric PKR.
-- Security: every table has row-level security; a signed-in user reads and writes only rows where
-- user_id = auth.uid(). The anon key alone reads nothing.

-- ---------------------------------------------------------------------------
-- updated_at helper
-- ---------------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- profiles: one row per user, created automatically at sign-up
-- ---------------------------------------------------------------------------
create table public.profiles (
  user_id          uuid primary key references auth.users (id) on delete cascade,
  display_name     text,
  city             text,
  is_filer         boolean not null default false,
  islamic_only     boolean not null default true,
  nisab_basis      text not null default 'silver'
                   check (nisab_basis in ('silver', 'gold')),
  explanation_mode text not null default 'answer'
                   check (explanation_mode in ('answer', 'reasoning')),
  -- Auto-capture is out of scope (decision D2), so new accounts start on manual.
  capture_mode     text not null default 'manual'
                   check (capture_mode in ('manual', 'review', 'trusted')),
  -- Null until the onboarding risk quiz is taken.
  risk_profile     text
                   check (risk_profile in ('conservative', 'balanced', 'growth')),
  view_density     text not null default 'simple'
                   check (view_density in ('simple', 'detailed')),
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- holdings
-- ---------------------------------------------------------------------------
create table public.holdings (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null default auth.uid() references auth.users (id) on delete cascade,
  -- Set only on rows copied by seed_demo_portfolio() (the Dart demo id, e.g. 'eq-mebl').
  demo_key         text,
  name             text not null check (length(trim(name)) > 0),
  subtitle         text not null default '',
  asset_class      text not null
                   check (asset_class in ('cash', 'property', 'equity', 'gold', 'committee', 'funds', 'savings', 'foreign')),
  value            numeric(18, 2) not null check (value >= 0),
  invested         numeric(18, 2) not null default 0 check (invested >= 0),
  valuation_source text not null default 'manual'
                   check (valuation_source in ('market', 'contractual', 'manual', 'estimated')),
  liquidity        text not null default 'instant'
                   check (liquidity in ('instant', 'days', 'weeks', 'locked')),
  last_priced      timestamptz not null default now(),
  quantity         numeric(20, 8),
  unit             text,
  unit_price       numeric(18, 4),
  day_change_pct   numeric(8, 2) not null default 0,
  shariah          text not null default 'notApplicable'
                   check (shariah in ('compliant', 'nonCompliant', 'review', 'notApplicable')),
  zakatable        boolean not null default true,
  zakat_basis_note text,
  institution      text not null default '',
  notes            text,
  income_per_month numeric(18, 2) not null default 0,
  value_low        numeric(18, 2),
  value_high       numeric(18, 2),
  tags             text[] not null default '{}',
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  unique (user_id, demo_key),
  check (value_low is null or value_high is null or value_low <= value_high)
);
create index holdings_user_id_idx on public.holdings (user_id);

-- ---------------------------------------------------------------------------
-- liabilities
-- ---------------------------------------------------------------------------
create table public.liabilities (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null default auth.uid() references auth.users (id) on delete cascade,
  demo_key         text,
  name             text not null check (length(trim(name)) > 0),
  institution      text not null default '',
  outstanding      numeric(18, 2) not null check (outstanding >= 0),
  monthly_payment  numeric(18, 2) not null default 0 check (monthly_payment >= 0),
  rate_pct         numeric(6, 2) not null default 0 check (rate_pct >= 0),
  ends_on          date not null,
  is_islamic       boolean not null default false,
  zakat_deductible boolean not null default false,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  unique (user_id, demo_key)
);
create index liabilities_user_id_idx on public.liabilities (user_id);

-- ---------------------------------------------------------------------------
-- goals
-- ---------------------------------------------------------------------------
create table public.goals (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null default auth.uid() references auth.users (id) on delete cascade,
  demo_key         text,
  name             text not null check (length(trim(name)) > 0),
  icon             text not null default '🎯',
  target_today     numeric(18, 2) not null check (target_today > 0),
  saved            numeric(18, 2) not null default 0 check (saved >= 0),
  target_date      date not null,
  monthly          numeric(18, 2) not null default 0 check (monthly >= 0),
  inflation_pct    numeric(6, 2) not null default 0,
  note             text,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  unique (user_id, demo_key)
);
create index goals_user_id_idx on public.goals (user_id);

-- ---------------------------------------------------------------------------
-- committees (BC / kameti)
-- ---------------------------------------------------------------------------
create table public.committees (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null default auth.uid() references auth.users (id) on delete cascade,
  demo_key         text,
  name             text not null check (length(trim(name)) > 0),
  monthly_amount   numeric(18, 2) not null check (monthly_amount > 0),
  members          integer not null check (members > 1),
  current_month    integer not null check (current_month >= 1),
  my_payout_month  integer not null check (my_payout_month >= 1),
  organiser        text not null default '',
  started_on       date not null,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  unique (user_id, demo_key),
  check (my_payout_month <= members)
);
create index committees_user_id_idx on public.committees (user_id);

-- ---------------------------------------------------------------------------
-- activity_log: append-only audit trail (same entries AppState writes today)
-- ---------------------------------------------------------------------------
create table public.activity_log (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null default auth.uid() references auth.users (id) on delete cascade,
  message          text not null check (length(trim(message)) > 0),
  created_at       timestamptz not null default now()
);
create index activity_log_user_created_idx on public.activity_log (user_id, created_at desc);

-- ---------------------------------------------------------------------------
-- updated_at triggers
-- ---------------------------------------------------------------------------
create trigger profiles_set_updated_at    before update on public.profiles    for each row execute function public.set_updated_at();
create trigger holdings_set_updated_at    before update on public.holdings    for each row execute function public.set_updated_at();
create trigger liabilities_set_updated_at before update on public.liabilities for each row execute function public.set_updated_at();
create trigger goals_set_updated_at       before update on public.goals       for each row execute function public.set_updated_at();
create trigger committees_set_updated_at  before update on public.committees  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Row-level security: each user sees and changes only their own rows
-- ---------------------------------------------------------------------------
alter table public.profiles     enable row level security;
alter table public.holdings     enable row level security;
alter table public.liabilities  enable row level security;
alter table public.goals        enable row level security;
alter table public.committees   enable row level security;
alter table public.activity_log enable row level security;

-- profiles: the row is created by the sign-up trigger; users read and update it, never insert or delete it.
create policy "profiles: read own"   on public.profiles for select to authenticated using ((select auth.uid()) = user_id);
create policy "profiles: update own" on public.profiles for update to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

-- holdings, liabilities, goals, committees: full CRUD on own rows.
create policy "holdings: read own"   on public.holdings for select to authenticated using ((select auth.uid()) = user_id);
create policy "holdings: insert own" on public.holdings for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "holdings: update own" on public.holdings for update to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "holdings: delete own" on public.holdings for delete to authenticated using ((select auth.uid()) = user_id);

create policy "liabilities: read own"   on public.liabilities for select to authenticated using ((select auth.uid()) = user_id);
create policy "liabilities: insert own" on public.liabilities for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "liabilities: update own" on public.liabilities for update to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "liabilities: delete own" on public.liabilities for delete to authenticated using ((select auth.uid()) = user_id);

create policy "goals: read own"   on public.goals for select to authenticated using ((select auth.uid()) = user_id);
create policy "goals: insert own" on public.goals for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "goals: update own" on public.goals for update to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "goals: delete own" on public.goals for delete to authenticated using ((select auth.uid()) = user_id);

create policy "committees: read own"   on public.committees for select to authenticated using ((select auth.uid()) = user_id);
create policy "committees: insert own" on public.committees for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "committees: update own" on public.committees for update to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "committees: delete own" on public.committees for delete to authenticated using ((select auth.uid()) = user_id);

-- activity_log: append-only, so read and insert only (no update or delete policy).
create policy "activity_log: read own"   on public.activity_log for select to authenticated using ((select auth.uid()) = user_id);
create policy "activity_log: insert own" on public.activity_log for insert to authenticated with check ((select auth.uid()) = user_id);

-- ---------------------------------------------------------------------------
-- Create a profile row when a user signs up
-- ---------------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (user_id, display_name)
  values (new.id, nullif(trim(new.raw_user_meta_data ->> 'display_name'), ''))
  on conflict (user_id) do nothing;
  return new;
end;
$$;
revoke execute on function public.handle_new_user() from public, anon, authenticated;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();
