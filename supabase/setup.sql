-- Robiz secure account backend (Supabase)
-- Run this in Supabase Dashboard -> SQL Editor.
-- Replace the email in the final UPDATE with the admin account email you control.

create table if not exists public.robiz_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  nickname text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint robiz_nickname_length check (char_length(nickname) between 3 and 16),
  constraint robiz_nickname_format check (nickname ~ '^[A-Za-z0-9_]+$')
);

create unique index if not exists robiz_profiles_nickname_ci
  on public.robiz_profiles (lower(nickname));

alter table public.robiz_profiles enable row level security;

-- A signed-in user may read their own profile.
create policy "read own Robiz profile"
  on public.robiz_profiles for select
  to authenticated
  using (auth.uid() = user_id);

-- A signed-in user may create a profile only for themselves.
create policy "create own Robiz profile"
  on public.robiz_profiles for insert
  to authenticated
  with check (auth.uid() = user_id);

-- A signed-in user may update only their own profile.
create policy "update own Robiz profile"
  on public.robiz_profiles for update
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Never allow browser clients to assign roles. Admin role is read only from
-- auth.users.raw_app_meta_data, which ordinary users cannot edit.
create or replace function public.robiz_is_admin()
returns boolean
language sql
stable
security invoker
set search_path = ''
as $$
  select coalesce((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin', false);
$$;

-- Optional protected admin-only table for future moderation/admin data.
create table if not exists public.robiz_admin_audit (
  id bigint generated always as identity primary key,
  actor uuid not null references auth.users(id),
  action text not null,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
alter table public.robiz_admin_audit enable row level security;

create policy "admins read Robiz audit"
  on public.robiz_admin_audit for select
  to authenticated
  using (public.robiz_is_admin());

create policy "admins write Robiz audit"
  on public.robiz_admin_audit for insert
  to authenticated
  with check (public.robiz_is_admin() and actor = auth.uid());

-- After creating the admin user through Supabase Auth, run this separately:
-- Replace the email below with the exact email used for that account.
-- update auth.users
-- set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb)
--   || '{"role":"admin"}'::jsonb
-- where email = 'YOUR_ADMIN_EMAIL';
--
-- Do NOT use user_metadata for roles. Do NOT put the service_role key in the
-- website. Keep only the Supabase project URL and anon/publishable key in HTML.
