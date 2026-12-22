-- Robiz Online 2.0 security hardening
-- Keep client-side economy values read-only; trusted server functions own rewards.
begin;

drop policy if exists "Players insert own stats" on public.robiz_player_stats;
drop policy if exists "Players update own stats" on public.robiz_player_stats;
drop policy if exists "Players add own inventory rows" on public.robiz_inventory;
drop policy if exists "Players update own inventory rows" on public.robiz_inventory;
drop policy if exists "Players delete own inventory rows" on public.robiz_inventory;
drop policy if exists "Players claim own daily reward" on public.robiz_daily_claims;

revoke insert, update, delete on public.robiz_player_stats from anon, authenticated;
revoke insert, update, delete on public.robiz_inventory from anon, authenticated;
revoke insert, update, delete on public.robiz_daily_claims from anon, authenticated;

-- Daily reward is atomic and cannot be claimed twice for the same UTC date.
create or replace function public.robiz_claim_daily_reward()
returns table (claimed boolean, reward integer, new_balance bigint)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_reward integer := 25;
  v_inserted integer;
  v_balance bigint;
begin
  if v_user is null then
    raise exception 'Authentication required';
  end if;

  insert into public.robiz_daily_claims(user_id, claim_date, reward_coins)
  values (v_user, (now() at time zone 'utc')::date, v_reward)
  on conflict (user_id, claim_date) do nothing;

  get diagnostics v_inserted = row_count;
  if v_inserted = 0 then
    select coalesce(s.coins, 0) into v_balance
    from public.robiz_player_stats s where s.user_id = v_user;
    return query select false, 0, coalesce(v_balance, 0);
    return;
  end if;

  insert into public.robiz_player_stats(user_id, coins, updated_at)
  values (v_user, v_reward, now())
  on conflict (user_id) do update
    set coins = public.robiz_player_stats.coins + excluded.coins,
        updated_at = now()
  returning coins into v_balance;

  return query select true, v_reward, v_balance;
end;
$$;

revoke all on function public.robiz_claim_daily_reward() from public;
grant execute on function public.robiz_claim_daily_reward() to authenticated;

commit;
