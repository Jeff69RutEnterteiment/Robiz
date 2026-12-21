-- Robiz public player directory.
-- Run once in Supabase Dashboard -> SQL Editor.
-- Exposes nicknames only; it does not expose emails, auth metadata, or user IDs.

create or replace view public.robiz_public_profiles as
select nickname
from public.robiz_profiles;

grant select on public.robiz_public_profiles to authenticated;
