-- One net-worth reading per user per day, written by the app when it loads, used for the history chart.
create table public.net_worth_snapshots (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  snapshot_date date not null,
  total_assets numeric not null check (total_assets >= 0),
  total_liabilities numeric not null check (total_liabilities >= 0),
  net_worth numeric not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, snapshot_date)
);

alter table public.net_worth_snapshots enable row level security;

create policy "net_worth_snapshots: read own" on public.net_worth_snapshots
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "net_worth_snapshots: insert own" on public.net_worth_snapshots
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "net_worth_snapshots: update own" on public.net_worth_snapshots
  for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

create trigger net_worth_snapshots_set_updated_at
  before update on public.net_worth_snapshots
  for each row execute function public.set_updated_at();
