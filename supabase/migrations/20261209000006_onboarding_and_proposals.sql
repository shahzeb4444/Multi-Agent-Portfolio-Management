-- Onboarding investor answers, a ticker on holdings, and accepted portfolio proposals (plan F1, D18-D22).
-- Additive only: five columns on profiles, one on holdings, one new table. Safe to run on the existing project.
-- NOT APPLIED to the Supabase project from the app repo: apply it in the SQL editor (or the Supabase CLI) before using
-- Supabase mode with this build. Until it is applied, saving an equity or the onboarding answers fails with a visible message.

-- The answers asked after the risk questions. All optional: null means "not answered" (skipped, or an account that
-- finished onboarding before this migration). The values are the ids the backend's POST /advise/starter accepts.
alter table public.profiles
  add column if not exists goal text
    check (goal is null or goal in ('growth', 'income', 'stability', 'preserve')),
  add column if not exists horizon text
    check (horizon is null or horizon in ('under_1y', '1_3y', '3y_plus')),
  add column if not exists investable_amount numeric(18,2)
    check (investable_amount is null or investable_amount > 0),
  add column if not exists monthly_topup numeric(18,2)
    check (monthly_topup is null or monthly_topup >= 0),
  add column if not exists experience text
    check (experience is null or experience in ('beginner', 'intermediate', 'expert'));

-- The PSX symbol of an equity, so the advisor can look it up. Null for every other asset class (and for an equity
-- entered without one). Upper case, 1 to 12 letters or digits, '.' or '-' allowed after the first.
alter table public.holdings
  add column if not exists ticker text;

alter table public.holdings
  add constraint holdings_ticker_format
    check (ticker is null or ticker ~ '^[A-Z0-9][A-Z0-9.-]{0,11}$');

alter table public.holdings
  add constraint holdings_ticker_equity_only
    check (ticker is null or asset_class = 'equity');

-- One row per accepted starter portfolio: what the app asked (request) and the backend's whole reply (reply), so the
-- proposal can be shown and graded later without the debate service, which keeps its jobs in memory only.
-- The app writes a row only when the user accepts ("Not now" keeps nothing, D20); accepted and accepted_at stay
-- together so a later "accept" can also be an update.
create table if not exists public.portfolio_proposals (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  request jsonb not null,
  reply jsonb not null,
  accepted boolean not null default false,
  accepted_at timestamptz,
  check ((accepted and accepted_at is not null) or (not accepted and accepted_at is null))
);

create index if not exists portfolio_proposals_user_created on public.portfolio_proposals (user_id, created_at desc);

alter table public.portfolio_proposals enable row level security;

create policy "portfolio_proposals: read own" on public.portfolio_proposals
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "portfolio_proposals: insert own" on public.portfolio_proposals
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "portfolio_proposals: update own" on public.portfolio_proposals
  for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
-- No delete policy: a proposal stays with the account (deleted with it).
