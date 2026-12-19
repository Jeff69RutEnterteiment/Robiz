-- Robiz multiplayer: run in Supabase Dashboard -> SQL Editor.
-- Enables public Realtime Presence + Broadcast only for the Robiz world channel.
-- Anyone with the project URL/key can join this public room; do not send secrets here.

alter table realtime.messages enable row level security;

drop policy if exists "Robiz world can read realtime messages" on realtime.messages;
create policy "Robiz world can read realtime messages"
on realtime.messages
for select
to anon, authenticated
using (realtime.topic() = 'robiz-world');

drop policy if exists "Robiz world can send realtime messages" on realtime.messages;
create policy "Robiz world can send realtime messages"
on realtime.messages
for insert
to anon, authenticated
with check (realtime.topic() = 'robiz-world');
