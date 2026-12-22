-- Robiz Online 2.0 foundation
-- Apply this migration in Supabase SQL Editor. Existing auth/profile/place tables are untouched.
begin;

create table if not exists public.robiz_player_stats (
  user_id uuid primary key references auth.users(id) on delete cascade,
  xp bigint not null default 0 check (xp >= 0),
  level integer not null default 1 check (level >= 1),
  coins bigint not null default 0 check (coins >= 0),
  wins bigint not null default 0 check (wins >= 0),
  play_seconds bigint not null default 0 check (play_seconds >= 0),
  updated_at timestamptz not null default now()
);

create table if not exists public.robiz_player_saves (
  user_id uuid primary key references auth.users(id) on delete cascade,
  save_data jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

create table if not exists public.robiz_inventory (
  user_id uuid not null references auth.users(id) on delete cascade,
  item_id text not null check (length(item_id) between 1 and 100),
  quantity integer not null default 1 check (quantity between 1 and 100000),
  acquired_at timestamptz not null default now(),
  metadata jsonb not null default '{}'::jsonb,
  primary key (user_id, item_id)
);

create table if not exists public.robiz_friend_requests (
  id bigint generated always as identity primary key,
  sender_id uuid not null references auth.users(id) on delete cascade,
  receiver_id uuid not null references auth.users(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending','accepted','declined','cancelled')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (sender_id <> receiver_id),
  unique (sender_id, receiver_id)
);

create table if not exists public.robiz_messages (
  id bigint generated always as identity primary key,
  sender_id uuid not null references auth.users(id) on delete cascade,
  receiver_id uuid not null references auth.users(id) on delete cascade,
  body text not null check (length(trim(body)) between 1 and 1000),
  created_at timestamptz not null default now(),
  read_at timestamptz,
  check (sender_id <> receiver_id)
);
create index if not exists robiz_messages_pair_created_idx
  on public.robiz_messages (sender_id, receiver_id, created_at desc);

create table if not exists public.robiz_notifications (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  kind text not null check (length(kind) between 1 and 60),
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  read_at timestamptz
);
create index if not exists robiz_notifications_user_created_idx
  on public.robiz_notifications (user_id, created_at desc);

create table if not exists public.robiz_daily_claims (
  user_id uuid not null references auth.users(id) on delete cascade,
  claim_date date not null default (now() at time zone 'utc')::date,
  reward_coins integer not null default 25 check (reward_coins between 0 and 100000),
  claimed_at timestamptz not null default now(),
  primary key (user_id, claim_date)
);

alter table public.robiz_player_stats enable row level security;
alter table public.robiz_player_saves enable row level security;
alter table public.robiz_inventory enable row level security;
alter table public.robiz_friend_requests enable row level security;
alter table public.robiz_messages enable row level security;
alter table public.robiz_notifications enable row level security;
alter table public.robiz_daily_claims enable row level security;

-- Public leaderboard data; each player may change only their own row.
drop policy if exists "Robiz stats are readable by everyone" on public.robiz_player_stats;
create policy "Robiz stats are readable by everyone" on public.robiz_player_stats
  for select to anon, authenticated using (true);
drop policy if exists "Players insert own stats" on public.robiz_player_stats;
create policy "Players insert own stats" on public.robiz_player_stats
  for insert to authenticated with check (auth.uid() = user_id);
drop policy if exists "Players update own stats" on public.robiz_player_stats;
create policy "Players update own stats" on public.robiz_player_stats
  for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists "Players read own save" on public.robiz_player_saves;
create policy "Players read own save" on public.robiz_player_saves
  for select to authenticated using (auth.uid() = user_id);
drop policy if exists "Players create own save" on public.robiz_player_saves;
create policy "Players create own save" on public.robiz_player_saves
  for insert to authenticated with check (auth.uid() = user_id);
drop policy if exists "Players update own save" on public.robiz_player_saves;
create policy "Players update own save" on public.robiz_player_saves
  for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists "Players read own inventory" on public.robiz_inventory;
create policy "Players read own inventory" on public.robiz_inventory
  for select to authenticated using (auth.uid() = user_id);
drop policy if exists "Players add own inventory rows" on public.robiz_inventory;
create policy "Players add own inventory rows" on public.robiz_inventory
  for insert to authenticated with check (auth.uid() = user_id);
drop policy if exists "Players update own inventory rows" on public.robiz_inventory;
create policy "Players update own inventory rows" on public.robiz_inventory
  for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists "Players delete own inventory rows" on public.robiz_inventory;
create policy "Players delete own inventory rows" on public.robiz_inventory
  for delete to authenticated using (auth.uid() = user_id);

drop policy if exists "Players read related friend requests" on public.robiz_friend_requests;
create policy "Players read related friend requests" on public.robiz_friend_requests
  for select to authenticated using (auth.uid() = sender_id or auth.uid() = receiver_id);
drop policy if exists "Players send friend requests" on public.robiz_friend_requests;
create policy "Players send friend requests" on public.robiz_friend_requests
  for insert to authenticated with check (auth.uid() = sender_id and status = 'pending');
drop policy if exists "Players update received friend requests" on public.robiz_friend_requests;
create policy "Players update received friend requests" on public.robiz_friend_requests
  for update to authenticated using (auth.uid() = receiver_id)
  with check (auth.uid() = receiver_id and status in ('accepted','declined'));

drop policy if exists "Players read sent or received messages" on public.robiz_messages;
create policy "Players read sent or received messages" on public.robiz_messages
  for select to authenticated using (auth.uid() = sender_id or auth.uid() = receiver_id);
drop policy if exists "Players send messages as themselves" on public.robiz_messages;
create policy "Players send messages as themselves" on public.robiz_messages
  for insert to authenticated with check (auth.uid() = sender_id);

drop policy if exists "Players read own notifications" on public.robiz_notifications;
create policy "Players read own notifications" on public.robiz_notifications
  for select to authenticated using (auth.uid() = user_id);
drop policy if exists "Players mark own notifications read" on public.robiz_notifications;
create policy "Players mark own notifications read" on public.robiz_notifications
  for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists "Players read own daily claims" on public.robiz_daily_claims;
create policy "Players read own daily claims" on public.robiz_daily_claims
  for select to authenticated using (auth.uid() = user_id);
drop policy if exists "Players claim own daily reward" on public.robiz_daily_claims;
create policy "Players claim own daily reward" on public.robiz_daily_claims
  for insert to authenticated with check (auth.uid() = user_id);

grant select on public.robiz_player_stats to anon, authenticated;
grant select, insert, update on public.robiz_player_saves to authenticated;
grant select, insert, update, delete on public.robiz_inventory to authenticated;
grant select, insert, update on public.robiz_friend_requests to authenticated;
grant select, insert on public.robiz_messages to authenticated;
grant select, update on public.robiz_notifications to authenticated;
grant select, insert on public.robiz_daily_claims to authenticated;

commit;
