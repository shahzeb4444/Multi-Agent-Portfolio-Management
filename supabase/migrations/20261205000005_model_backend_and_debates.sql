-- Model backend choice (Local / Claude / Codex) and saved debates, per user (plan step 11, D15).
-- Additive only: one column on profiles, one new table. Safe to run on the existing project.

-- Which backend the user's debates run on. The app's menu switch writes it; the debate service reads it from each request.
alter table public.profiles
  add column if not exists model_backend text not null default 'local'
  check (model_backend in ('local', 'claude', 'codex'));

-- One row per finished debate the user ran from the app: the summary the app lists, plus the backend's whole reply (payload) so a
-- run can be shown again without the debate service. The debate service keeps its own copy too (run_id links them).
create table if not exists public.debate_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  run_id text not null,
  ticker text not null check (char_length(ticker) between 1 and 12),
  as_of date not null,
  horizon_days int not null check (horizon_days in (1, 2, 5)),
  level text not null check (level in ('L0', 'L1', 'L2')),
  backend text not null check (backend in ('local', 'claude', 'codex')),
  provider text not null default '',
  model text not null default '',
  plain_direction text,
  final_direction text,
  final_confidence numeric check (final_confidence is null or (final_confidence >= 0 and final_confidence <= 1)),
  abstained boolean,
  faith_composite numeric check (faith_composite is null or (faith_composite >= 0 and faith_composite <= 1)),
  payload jsonb not null,
  created_at timestamptz not null default now(),
  unique (user_id, run_id)
);

create index if not exists debate_sessions_user_created on public.debate_sessions (user_id, created_at desc);

alter table public.debate_sessions enable row level security;

create policy "debate_sessions: read own" on public.debate_sessions
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "debate_sessions: insert own" on public.debate_sessions
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "debate_sessions: delete own" on public.debate_sessions
  for delete to authenticated using ((select auth.uid()) = user_id);
