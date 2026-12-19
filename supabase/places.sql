-- Robiz shared community places
-- Run once in Supabase Dashboard -> SQL Editor.
create table if not exists public.robiz_places (
  place_id text primary key,
  owner_id uuid not null references auth.users(id) on delete cascade,
  title text not null check (char_length(title) between 1 and 28),
  payload jsonb not null check (jsonb_typeof(payload) = 'object' and pg_column_size(payload) < 500000),
  updated_at timestamptz not null default now()
);

alter table public.robiz_places enable row level security;

grant select on public.robiz_places to anon, authenticated;
grant insert, update, delete on public.robiz_places to authenticated;

drop policy if exists "Robiz places are visible to everyone" on public.robiz_places;
create policy "Robiz places are visible to everyone"
on public.robiz_places for select
to anon, authenticated
using (true);

drop policy if exists "Players publish their own places" on public.robiz_places;
create policy "Players publish their own places"
on public.robiz_places for insert
to authenticated
with check (auth.uid() = owner_id);

drop policy if exists "Players update their own places" on public.robiz_places;
create policy "Players update their own places"
on public.robiz_places for update
to authenticated
using (auth.uid() = owner_id)
with check (auth.uid() = owner_id);

drop policy if exists "Players unpublish their own places" on public.robiz_places;
create policy "Players unpublish their own places"
on public.robiz_places for delete
to authenticated
using (auth.uid() = owner_id);
