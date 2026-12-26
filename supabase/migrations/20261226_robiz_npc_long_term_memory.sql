-- Robiz NPC long-term memory (per signed-in player and NPC).
-- Run this once in Supabase SQL Editor.
create table if not exists public.robiz_npc_memories (
  user_id uuid not null references auth.users(id) on delete cascade,
  bot_name text not null,
  memory text not null default '',
  updated_at timestamptz not null default now(),
  primary key (user_id, bot_name)
);

create table if not exists public.robiz_npc_memory_events (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  bot_name text not null,
  role text not null check (role in ('user','assistant')),
  content text not null check (char_length(content) <= 1000),
  created_at timestamptz not null default now()
);

create index if not exists robiz_npc_memory_events_lookup
  on public.robiz_npc_memory_events (user_id, bot_name, id desc);

alter table public.robiz_npc_memories enable row level security;
alter table public.robiz_npc_memory_events enable row level security;

drop policy if exists "Players read own NPC memories" on public.robiz_npc_memories;
create policy "Players read own NPC memories" on public.robiz_npc_memories
  for select to authenticated using (auth.uid() = user_id);
drop policy if exists "Players insert own NPC memories" on public.robiz_npc_memories;
create policy "Players insert own NPC memories" on public.robiz_npc_memories
  for insert to authenticated with check (auth.uid() = user_id);
drop policy if exists "Players update own NPC memories" on public.robiz_npc_memories;
create policy "Players update own NPC memories" on public.robiz_npc_memories
  for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists "Players delete own NPC memories" on public.robiz_npc_memories;
create policy "Players delete own NPC memories" on public.robiz_npc_memories
  for delete to authenticated using (auth.uid() = user_id);

drop policy if exists "Players read own NPC memory events" on public.robiz_npc_memory_events;
create policy "Players read own NPC memory events" on public.robiz_npc_memory_events
  for select to authenticated using (auth.uid() = user_id);
drop policy if exists "Players insert own NPC memory events" on public.robiz_npc_memory_events;
create policy "Players insert own NPC memory events" on public.robiz_npc_memory_events
  for insert to authenticated with check (auth.uid() = user_id);
drop policy if exists "Players delete own NPC memory events" on public.robiz_npc_memory_events;
create policy "Players delete own NPC memory events" on public.robiz_npc_memory_events
  for delete to authenticated using (auth.uid() = user_id);

grant select, insert, update, delete on public.robiz_npc_memories to authenticated;
grant select, insert, delete on public.robiz_npc_memory_events to authenticated;
grant usage, select on sequence public.robiz_npc_memory_events_id_seq to authenticated;
