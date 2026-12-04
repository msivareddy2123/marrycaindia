-- Plans: free 2 profiles/day, 3 months 10/day, 1 year unlimited + mobile numbers. Founding Members get 10/day.
do $mig$ begin
execute $f$ alter table public.profiles add column if not exists plan text $f$;
execute $f$ create table if not exists public.profile_views (
  user_id uuid not null references public.profiles(id) on delete cascade,
  profile_id uuid not null,
  day date not null default ((now() at time zone 'Asia/Kolkata')::date),
  primary key (user_id, profile_id, day)
) $f$;
execute $f$ alter table public.profile_views enable row level security $f$;
execute $f$ revoke all on public.profile_views from anon, authenticated $f$;
execute $f$
create or replace function public.plan_tier(uid uuid) returns text
language sql stable security definer set search_path = public as
$$ select coalesce((select case
        when coalesce(paid_until, 'epoch') > now() and plan = '1y' then 'unl'
        when founder or coalesce(paid_until, 'epoch') > now() then 'ten'
        else 'free' end
      from public.profiles where id = uid), 'free') $$
$f$;
execute $f$
create or replace function public.open_profile(pid uuid) returns jsonb
language plpgsql security definer set search_path = public as
$$
declare t text; lim int; used int;
begin
  if auth.uid() is null then return jsonb_build_object('ok', false, 'limit', 0, 'used', 0); end if;
  t := public.plan_tier(auth.uid());
  if t = 'unl' then return jsonb_build_object('ok', true, 'limit', 0, 'used', 0); end if;
  lim := case when t = 'ten' then 10 else 2 end;
  if exists (select 1 from public.profile_views where user_id = auth.uid() and profile_id = pid
             and day = (now() at time zone 'Asia/Kolkata')::date) then
    select count(*) into used from public.profile_views where user_id = auth.uid()
      and day = (now() at time zone 'Asia/Kolkata')::date;
    return jsonb_build_object('ok', true, 'limit', lim, 'used', used);
  end if;
  select count(*) into used from public.profile_views where user_id = auth.uid()
    and day = (now() at time zone 'Asia/Kolkata')::date;
  if used >= lim then return jsonb_build_object('ok', false, 'limit', lim, 'used', used); end if;
  insert into public.profile_views (user_id, profile_id) values (auth.uid(), pid) on conflict do nothing;
  return jsonb_build_object('ok', true, 'limit', lim, 'used', used + 1);
end
$$
$f$;
execute $f$ revoke all on function public.open_profile(uuid) from public, anon $f$;
execute $f$ grant execute on function public.open_profile(uuid) to authenticated $f$;
execute $f$ drop policy if exists contacts_select on public.contacts $f$;
execute $f$ create policy contacts_select on public.contacts for select to authenticated using (
  user_id = auth.uid()
  or (public.plan_tier(auth.uid()) = 'unl' and not public.blocked_either(auth.uid(), user_id))
) $f$;
execute $f$ drop policy if exists interests_insert on public.interests $f$;
execute $f$ create policy interests_insert on public.interests for insert to authenticated with check (
  from_id = auth.uid()
  and not public.blocked_either(from_id, to_id)
  and exists (select 1 from public.profiles p where p.id = to_id and not p.paused)
) $f$;
execute $f$ notify pgrst, 'reload schema' $f$;
end $mig$;
